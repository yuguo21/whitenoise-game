#include "llm_engine.h"

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include "llama.h"

#include <algorithm>
#include <chrono>
#include <cstring>
#include <random>

using namespace godot;

static bool g_backend_ready = false;

// 给 batch 填连续位置 token，只在最后一个 token 上要 logits（与官方 simple 示例一致）
static void batch_set_tokens(llama_batch_ext *batch, const llama_token *tokens, int32_t n_tokens, llama_pos pos_0) {
	llama_batch_ext_clear(batch);
	for (int32_t i = 0; i < n_tokens; ++i) {
		const int32_t idx = llama_batch_ext_add_token(batch, 0, tokens[i]);
		if (idx < 0) {
			continue;
		}
		const llama_pos pos = pos_0 + i;
		llama_batch_ext_set_pos(batch, idx, &pos);
	}
	llama_batch_ext_set_output_logits(batch, n_tokens - 1, true);
}

// 返回前缀中完整 UTF-8 字符的字节长度（不截断半个汉字）
static size_t utf8_complete_bytes(const std::string &s) {
	size_t i = 0;
	while (i < s.size()) {
		const unsigned char c = (unsigned char)s[i];
		size_t need = 1;
		if ((c & 0x80) == 0) {
			need = 1;
		} else if ((c & 0xE0) == 0xC0) {
			need = 2;
		} else if ((c & 0xF0) == 0xE0) {
			need = 3;
		} else if ((c & 0xF8) == 0xF0) {
			need = 4;
		} else {
			// 非法起始字节：跳过
			i += 1;
			continue;
		}
		if (i + need > s.size()) {
			break;
		}
		i += need;
	}
	return i;
}

LLMEngine::LLMEngine() {
}

LLMEngine::~LLMEngine() {
	_join_worker();
	_free_llama();
}

void LLMEngine::_bind_methods() {
	ClassDB::bind_method(D_METHOD("load_model", "path", "n_ctx", "n_threads"), &LLMEngine::load_model, DEFVAL(512), DEFVAL(4));
	ClassDB::bind_method(D_METHOD("is_loaded"), &LLMEngine::is_loaded);
	ClassDB::bind_method(D_METHOD("unload"), &LLMEngine::unload);
	ClassDB::bind_method(D_METHOD("generate", "prompt", "max_tokens", "temp", "top_p", "top_k", "repeat_penalty"), &LLMEngine::generate,
			DEFVAL(28), DEFVAL(0.7f), DEFVAL(0.9f), DEFVAL(40), DEFVAL(1.25f));
	ClassDB::bind_method(D_METHOD("is_busy"), &LLMEngine::is_busy);
	ClassDB::bind_method(D_METHOD("poll"), &LLMEngine::poll);
	ClassDB::bind_method(D_METHOD("stop"), &LLMEngine::stop);
	ClassDB::bind_method(D_METHOD("last_error"), &LLMEngine::last_error);
	ClassDB::bind_method(D_METHOD("last_elapsed_ms"), &LLMEngine::last_elapsed_ms);
}

void LLMEngine::_free_llama() {
	if (_ctx != nullptr) {
		llama_free(_ctx);
		_ctx = nullptr;
	}
	if (_model != nullptr) {
		llama_model_free(_model);
		_model = nullptr;
	}
}

void LLMEngine::_join_worker() {
	_cancel.store(true);
	if (_thread.joinable()) {
		_thread.join();
	}
	_busy.store(false);
}

bool LLMEngine::load_model(const String &path, int n_ctx, int n_threads) {
	_join_worker();
	_free_llama();
	{
		std::lock_guard<std::mutex> lk(_mtx);
		_out.clear();
		_err.clear();
	}
	_n_ctx = std::max(128, n_ctx);
	_n_threads = std::max(1, n_threads);
	_model_path = path.utf8().get_data();
	if (_model_path.empty()) {
		std::lock_guard<std::mutex> lk(_mtx);
		_err = "模型路径为空";
		return false;
	}

	if (!g_backend_ready) {
		llama_backend_init();
		g_backend_ready = true;
	}

	llama_model_params mparams = llama_model_default_params();
	mparams.n_gpu_layers = 0;
	_model = llama_model_load_from_file(_model_path.c_str(), mparams);
	if (_model == nullptr) {
		std::lock_guard<std::mutex> lk(_mtx);
		_err = "模型加载失败：" + _model_path;
		return false;
	}

	llama_context_params cparams = llama_context_default_params();
	cparams.n_ctx = (uint32_t)_n_ctx;
	cparams.n_batch = 256;
	cparams.n_threads = _n_threads;
	cparams.n_threads_batch = _n_threads;
	cparams.no_perf = true;
	_ctx = llama_init_from_model(_model, cparams);
	if (_ctx == nullptr) {
		_free_llama();
		std::lock_guard<std::mutex> lk(_mtx);
		_err = "创建推理上下文失败";
		return false;
	}
	return true;
}

bool LLMEngine::is_loaded() const {
	return _model != nullptr && _ctx != nullptr;
}

void LLMEngine::unload() {
	_join_worker();
	_free_llama();
}

void LLMEngine::generate(const String &prompt, int max_tokens, float temp, float top_p, int top_k, float repeat_penalty) {
	if (_model == nullptr || _ctx == nullptr) {
		std::lock_guard<std::mutex> lk(_mtx);
		_err = "模型尚未加载";
		return;
	}
	_join_worker();
	{
		std::lock_guard<std::mutex> lk(_mtx);
		_out.clear();
		_err.clear();
	}
	_cancel.store(false);
	_busy.store(true);
	const std::string p = prompt.utf8().get_data();
	_thread = std::thread(&LLMEngine::_worker, this, p, std::max(1, max_tokens), temp, top_p, std::max(1, top_k), repeat_penalty);
}

bool LLMEngine::is_busy() const {
	return _busy.load();
}

String LLMEngine::poll() {
	std::string out;
	{
		std::lock_guard<std::mutex> lk(_mtx);
		out.swap(_out);
	}
	if (out.empty()) {
		return String();
	}
	return String::utf8(out.c_str(), (int)out.size());
}

void LLMEngine::stop() {
	_cancel.store(true);
	_join_worker();
}

String LLMEngine::last_error() const {
	std::lock_guard<std::mutex> lk(const_cast<std::mutex &>(_mtx));
	return String::utf8(_err.c_str(), (int)_err.size());
}

double LLMEngine::last_elapsed_ms() const {
	std::lock_guard<std::mutex> lk(const_cast<std::mutex &>(_mtx));
	return _elapsed_ms;
}

void LLMEngine::_push_output(const std::string &complete_utf8) {
	if (complete_utf8.empty()) {
		return;
	}
	std::lock_guard<std::mutex> lk(_mtx);
	_out += complete_utf8;
}

void LLMEngine::_worker(std::string prompt, int max_tokens, float temp, float top_p, int top_k, float repeat_penalty) {
	const auto t0 = std::chrono::steady_clock::now();
	std::string pending; // 跨 token 的半个汉字先留在这里
	std::string error;
	bool stopped_by_newline = false;

	const llama_vocab *vocab = llama_model_get_vocab(_model);

	// 1. 切 token
	std::vector<llama_token> tokens;
	{
		const int32_t n = -llama_tokenize(vocab, prompt.c_str(), (int32_t)prompt.size(), nullptr, 0, true, true);
		if (n <= 0) {
			error = "提示词分词失败";
		} else {
			tokens.resize((size_t)n);
			if (llama_tokenize(vocab, prompt.c_str(), (int32_t)prompt.size(), tokens.data(), n, true, true) < 0) {
				error = "提示词分词失败";
				tokens.clear();
			}
		}
	}

	// 2. 清空上一轮 KV，准备 batch 与采样器
	llama_batch_ext *batch = nullptr;
	llama_sampler *smpl = nullptr;
	if (error.empty()) {
		llama_memory_clear(llama_get_memory(_ctx), true);

		// 超长时保留 BOS + 末尾 token，给生成留出空间
		const int max_prompt = std::max(16, _n_ctx - max_tokens - 8);
		if ((int)tokens.size() > max_prompt) {
			std::vector<llama_token> cut;
			cut.reserve((size_t)max_prompt);
			if (!tokens.empty()) {
				cut.push_back(tokens[0]);
			}
			const int keep_tail = max_prompt - (int)cut.size();
			cut.insert(cut.end(), tokens.end() - keep_tail, tokens.end());
			tokens.swap(cut);
		}

		llama_sampler_chain_params sparams = llama_sampler_chain_default_params();
		sparams.no_perf = true;
		smpl = llama_sampler_chain_init(sparams);
		llama_sampler_chain_add(smpl, llama_sampler_init_penalties(
				llama_vocab_n_tokens(vocab), 64, repeat_penalty, 0.0f, 0.0f));
		llama_sampler_chain_add(smpl, llama_sampler_init_top_k(top_k));
		llama_sampler_chain_add(smpl, llama_sampler_init_top_p(top_p, 1));
		if (temp <= 0.01f) {
			llama_sampler_chain_add(smpl, llama_sampler_init_greedy());
		} else {
			llama_sampler_chain_add(smpl, llama_sampler_init_temp_ext(temp, 0.0f, 1.0f));
			std::random_device rd;
			llama_sampler_chain_add(smpl, llama_sampler_init_dist(rd()));
		}

		batch = llama_batch_ext_init(_ctx);
		if (batch == nullptr) {
			error = "创建 batch 失败";
		}
	}

	// 3. 预填充提示词
	if (error.empty()) {
		const int32_t n_prompt = (int32_t)tokens.size();
		// 按 n_batch=256 分块喂入
		int32_t off = 0;
		while (off < n_prompt && error.empty()) {
			const int32_t chunk = std::min<int32_t>(256, n_prompt - off);
			batch_set_tokens(batch, tokens.data() + off, chunk, off);
			if (llama_process(_ctx, LLAMA_PROCESS_TYPE_DECODE, batch) != 0) {
				error = "提示词推理失败";
				break;
			}
			off += chunk;
		}

		// 4. 逐 token 生成
		if (error.empty()) {
			int32_t n_pos = n_prompt;
			for (int i = 0; i < max_tokens; ++i) {
				if (_cancel.load()) {
					break;
				}
				const llama_token id = llama_sampler_sample(smpl, _ctx, -1);
				if (llama_vocab_is_eog(vocab, id)) {
					break;
				}
				char buf[128];
				const int32_t np = llama_token_to_piece(vocab, id, buf, (int32_t)sizeof(buf), 0, true);
				if (np > 0) {
					pending.append(buf, (size_t)np);
					// 遇到换行就停（弹幕只要一行）
					const size_t nl = pending.find('\n');
					if (nl != std::string::npos) {
						pending.resize(nl);
						if (!pending.empty()) {
							// 末尾可能有半个 UTF-8，交给完整长度裁一下
							const size_t ok = utf8_complete_bytes(pending);
							_push_output(pending.substr(0, ok));
						}
						pending.clear();
						stopped_by_newline = true;
					} else {
						const size_t ok = utf8_complete_bytes(pending);
						if (ok > 0) {
							_push_output(pending.substr(0, ok));
							pending.erase(0, ok);
						}
					}
				}
				if (stopped_by_newline || i == max_tokens - 1) {
					break;
				}
				batch_set_tokens(batch, &id, 1, n_pos);
				n_pos += 1;
				if (llama_process(_ctx, LLAMA_PROCESS_TYPE_DECODE, batch) != 0) {
					break;
				}
			}
		}
	}

	// 收尾：把残留的完整字符吐出去
	if (!pending.empty() && error.empty()) {
		const size_t ok = utf8_complete_bytes(pending);
		if (ok > 0) {
			_push_output(pending.substr(0, ok));
		}
	}
	if (batch != nullptr) {
		llama_batch_ext_free(batch);
	}
	if (smpl != nullptr) {
		llama_sampler_free(smpl);
	}

	const auto t1 = std::chrono::steady_clock::now();
	{
		std::lock_guard<std::mutex> lk(_mtx);
		if (!error.empty()) {
			_err = error;
		}
		_elapsed_ms = std::chrono::duration<double, std::milli>(t1 - t0).count();
	}
	_busy.store(false);
}