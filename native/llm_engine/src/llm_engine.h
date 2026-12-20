#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/string.hpp>

#include <atomic>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

struct llama_model;
struct llama_context;

// 轻量 llama.cpp 推理封装：加载 GGUF 模型，在后台线程逐 token 生成，GDScript 每帧 poll() 取增量文本
class LLMEngine : public godot::RefCounted {
	GDCLASS(LLMEngine, godot::RefCounted)

public:
	LLMEngine();
	~LLMEngine();

	// 同步加载模型（手机上约 0.2~0.5 秒），返回是否成功
	bool load_model(const godot::String &path, int n_ctx = 512, int n_threads = 4);
	bool is_loaded() const;
	void unload();

	// 异步开始生成；若正在生成会先停掉上一轮
	void generate(const godot::String &prompt, int max_tokens = 28, float temp = 0.7f,
			float top_p = 0.9f, int top_k = 40, float repeat_penalty = 1.25f);
	bool is_busy() const;

	// 取走自上次 poll 以来新生成的文本（UTF-8 完整字符）
	godot::String poll();
	void stop();

	godot::String last_error() const;
	double last_elapsed_ms() const;

protected:
	static void _bind_methods();

private:
	void _worker(std::string prompt, int max_tokens, float temp, float top_p, int top_k, float repeat_penalty);
	void _push_output(const std::string &complete_utf8);
	void _join_worker();
	void _free_llama();

	std::string _model_path;
	int _n_ctx = 512;
	int _n_threads = 4;

	llama_model *_model = nullptr;
	llama_context *_ctx = nullptr;

	std::thread _thread;
	std::atomic<bool> _busy{ false };
	std::atomic<bool> _cancel{ false };
	std::mutex _mtx;
	std::string _out; // 待取走的完整 UTF-8 文本
	std::string _err;
	double _elapsed_ms = 0.0;
};