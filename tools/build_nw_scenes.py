# -*- coding: utf-8 -*-
"""把 myNoise 剩下的全部生成器做成叙事场景（方案 B）：
读 D:/WorkSpace/myNoise/cfg/*.js -> 每个生成器一份 data/nw_<id>.json + nw_<id>.tscn + 拷贝音频 + data/nw_index.json
已手工做过的 11 个（DONE）跳过。"""
import os, re, json, shutil, sys

ROOT = r"D:\WorkSpace\myNoise"
GAME = os.path.join(ROOT, "game2d")
CFG = os.path.join(ROOT, "cfg")

DONE = {"THUNDER", "INTERGALACTIC", "ISOCHRONIC", "BUDDHIST", "FIREWORKS", "DUNGEON",
        "BERBER", "AUTUMNWALK", "PROPELLER", "CUSTOM_DARKWATERS", "CINEMATIC"}

# dir: (中文名, sky, ground, props, ambient, 简介, 额外)
# sky: day dawn dusk golden night starry moonlit pink sepia storm rain grey white space aurora teal violet cave warm_in cool_in dark_in red rose mint sea sunset ice
# ground: grass snow sand stone wood tiles metal road dirt cloud
# ambient: rain snow petals leaves dust embers fireflies spark bubbles mist sand streaks bats
T = {
"PIANO": ("钢琴", "warm_in", "wood", ["piano", "candle", "window", "bookshelf", "lamp"], ["dust"], "暖灯琴房里的三角钢琴与琴键回声", {}),
"PSYNESTHESIA": ("联觉幻象", "violet", "stone", ["crystal", "gear", "rings", "monument"], ["spark"], "紫色电子幻境：音序、鼓机与水晶光柱", {}),
"ANAMNESIS": ("追忆", "moonlit", "dirt", ["ruin", "bare", "monument", "lantern"], ["mist", "fireflies"], "月色下断壁残垣与幽灵般的低语", {}),
"JAMMER": ("干扰器", "cool_in", "metal", ["rack", "antenna", "gear", "fan"], ["spark"], "屏蔽机房里的噪波、地震与嘶嘶电流", {}),
"BAO": ("声之视界", "space", "metal", ["planet", "rocket", "crystal", "rings"], ["spark"], "深空里回响的宇宙微波与和弦", {}),
"MARIMBA": ("马林巴", "golden", "wood", ["marimba", "palm", "lantern", "bush"], ["leaves"], "金色黄昏下的马林巴琴与摇篮曲", {}),
"VIBRAPHONE2": ("银音漂流", "ice", "snow", ["crystal", "bare", "gong", "lantern"], ["snow", "spark"], "银白雪原上颤音琴的呼吸与夜曲", {}),
"BINAURAL": ("双耳节拍", "night", "stone", ["rings", "monument", "crystal", "lantern"], ["spark", "fireflies"], "夜色里层层叠加的双耳载波光环", {}),
"BLUE": ("夜蓝", "cool_in", "wood", ["bed", "window", "lamp", "plant"], ["dust"], "深蓝卧房里轻轻摇晃的夜曲", {}),
"CABIN": ("客舱", "dawn", "metal", ["window", "chair", "lamp", "skyline"], ["dust"], "云海之上的客舱：引擎低鸣与广播", {}),
"CAFE": ("咖啡馆", "warm_in", "tiles", ["table", "chair", "lamp", "window", "plant"], ["dust"], "暖光咖啡馆里的杯碟与谈笑", {}),
"RAIN3": ("帐上雨声", "rain", "grass", ["tent", "pine", "campfire", "rock"], ["rain", "mist"], "雨点敲打帐篷、篝火将熄的营地", {}),
"CARINTERIOR": ("车内", "rain", "road", ["car", "streetlamp", "skyline", "tree"], ["rain"], "雨夜车窗外滑过的街灯与路噪", {}),
"PURR": ("猫咪呼噜", "warm_in", "wood", ["cat", "sofa", "lamp", "plant", "fireplace"], ["dust"], "壁炉旁蜷成一团的猫与呼噜声", {}),
"VIETNAM": ("越南丛林", "teal", "grass", ["jungle", "reed", "stall", "rock"], ["bubbles", "fireflies"], "湿热丛林里的溪流、鸟鸣与夜声", {"water": True}),
"CHURCH": ("教堂追思", "dark_in", "stone", ["church", "candle", "pew", "window"], ["dust"], "烛光教堂里的钟声、圣咏与告别", {}),
"GREGORIAN": ("格里高利圣咏", "dark_in", "stone", ["church", "candle", "pew", "window"], ["dust"], "修道院烛光里的格里高利圣咏与回声", {}),
"CLOCK": ("钟表匠", "sepia", "wood", ["clock", "gear", "desk", "lamp"], ["dust"], "老钟表铺里滴答不停的座钟与齿轮", {}),
"TUNEDCAVE": ("冥想洞穴", "cave", "stone", ["crystal", "stalagmite", "monument"], ["bubbles", "mist"], "滴水回响的溶洞与漆黑暗调的催眠曲", {}),
"CUSTOM_LIBRARY": ("中世纪图书馆", "dark_in", "wood", ["bookshelf", "fireplace", "candle", "table", "window"], ["dust"], "古籍书架、壁炉与翻动纸页的静室", {}),
"CUSTOM_CITYRAIN": ("城中雨", "rain", "road", ["skyline", "streetlamp", "car", "stall"], ["rain"], "印度街头的雨、湿路与咖啡馆", {}),
"CUSTOM_WINDOWRAIN": ("窗边雨", "warm_in", "wood", ["window", "chair", "bookshelf", "lamp", "plant"], ["dust"], "阁楼窗边听雨，壁炉微响", {"win_rain": True}),
"CUSTOM_NAMEOFTHEROSE": ("玫瑰之名", "dark_in", "stone", ["abbey", "bookshelf", "candle", "ruin"], ["dust"], "修道院教堂、藏书室与晚祷", {}),
"DATACENTER": ("数据中心", "cool_in", "metal", ["rack", "rack", "gear", "fan"], ["spark"], "成排服务器机柜、冷却风扇与指示灯", {}),
"FLOATING": ("漂浮", "pink", "cloud", ["lantern", "planet", "crystal", "rings"], ["bubbles", "spark"], "云海之上轻轻漂浮的灯火与星球", {}),
"DEEPCHANT": ("深沉唱诵", "starry", "snow", ["buddha", "prayer_flags", "mountain", "lantern"], ["snow", "mist"], "星空雪山下的深沉咒音与喜马拉雅回声", {}),
"DESERTED": ("荒芜", "grey", "dirt", ["bare", "ruin", "house", "monument"], ["mist", "dust"], "灰雾中的废弃村落与怪异低鸣", {}),
"DISSOTRANCE": ("解离幻境", "violet", "stone", ["monument", "crystal", "rings", "stalagmite"], ["spark", "mist"], "紫雾中的石碑、洞窟与失重长廊", {}),
"VINTAGEVIBE": ("复古漫步", "sepia", "road", ["cassette", "streetlamp", "skyline", "house"], ["dust"], "旧磁带般的暮色街道与漫步回声", {}),
"NAUTILUS": ("鹦鹉螺之梦", "teal", "stone", ["nautilus", "jelly", "coral", "whale"], ["bubbles"], "深海里的鹦鹉螺、水母与电钢梦呓", {"water": True}),
"DUDUK": ("杜杜克笛", "dusk", "dirt", ["mountain", "ruin", "tree", "lantern"], ["leaves", "dust"], "黄昏高加索山谷里的杜杜克笛与低音管", {}),
"VINYL": ("黑胶唱机", "sepia", "wood", ["gramophone", "bookshelf", "lamp", "chair"], ["dust"], "老唱机、78 转唱片与划痕灰尘", {}),
"RPGFOREST": ("幽暗森林", "night", "grass", ["rpg_tree", "mushroom", "crystal", "bare"], ["fireflies", "mist"], "奇幻夜色中的幽暗森林、蘑菇与嚎叫", {}),
"CLASSROOM": ("考场", "cool_in", "tiles", ["desk", "chair", "clock", "window"], ["dust"], "考场里的翻卷声、咳嗽与圆珠笔声", {}),
"FAN": ("风扇", "cool_in", "wood", ["fan", "window", "sofa", "plant"], ["dust"], "房间里嗡嗡转动的风扇与空调", {}),
"FINWHALE": ("水下鲸歌", "teal", "stone", ["whale", "jelly", "coral", "rock"], ["bubbles"], "深蓝海底的长须鲸低鸣与氧气泡", {"water": True}),
"FIRE": ("壁炉", "dark_in", "wood", ["fireplace", "chair", "candle", "bookshelf"], ["embers"], "柴火噼啪：炉火、热炭与松木芳香", {}),
"FITNESS": ("健身房", "cool_in", "metal", ["dumbbell", "bench", "rack", "fan"], ["dust"], "健身房里的器械、喘息与节奏", {}),
"FORTYHZ": ("40赫兹", "violet", "metal", ["speaker", "rings", "monument", "crystal"], ["spark"], "40 赫兹低频重击与伽马波律动", {"shake": 0.35}),
"LISA": ("时空涟漪", "space", "metal", ["eclipse", "rings", "planet", "crystal"], ["spark"], "黑洞并合激起的时空涟漪", {}),
"GREY": ("灰噪音", "grey", "stone", ["monument", "rock", "lantern", "rings"], ["mist"], "灰色雾境里平滑均匀的灰噪音", {}),
"HANSHROOM": ("蘑菇幻境", "violet", "grass", ["mushroom", "mushroom", "fern", "crystal"], ["spark", "dust"], "迷幻的巨型蘑菇森林与酸性吉他", {"accent": "#66e0c8"}),
"HARBOR": ("港口小镇", "sea", "stone", ["sailboat", "lighthouse", "house", "pier", "birds"], ["bubbles"], "晴天港口：帆船、灯塔与码头的日常", {"water": True}),
"SUNIKWATER": ("治愈之水", "mint", "grass", ["bridge", "tree", "stone_lantern", "reed"], ["petals", "mist"], "清晨溪流、木桥与添水竹筒的清脆", {"water": True}),
"FRANCE": ("干雷阵雨", "storm", "dirt", ["house", "bare", "rock", "tree"], ["rain"], "雷声滚滚却迟迟不下的干雷阵雨", {"lightning": True}),
"NEWBORN": ("子宫", "rose", "stone", ["rings", "crystal", "jelly", "flower"], ["spark", "dust"], "温暖羊水般的心跳与呼吸包裹", {}),
"FACTORY": ("工业革命", "sepia", "metal", ["factory", "gear", "rack", "crane"], ["embers", "dust"], "蒸汽时代：烟囱、机械与滚烫炉火", {"shake": 0.15}),
"IONSTREAM": ("建筑师之蚀", "space", "metal", ["eclipse", "monument", "rings", "lantern"], ["spark"], "日蚀般的巨型光环与极简脉冲", {}),
"JAPANGARDEN": ("日本庭园", "mint", "grass", ["torii", "sakura", "stone_lantern", "bamboo", "bridge"], ["petals"], "枯山水、樱树与惊鹿竹筒的日式庭园", {}),
"JAPANSHRINE": ("日本神社", "dusk", "stone", ["shrine", "torii", "stone_lantern", "sakura"], ["petals"], "暮色神社：鸟居、石灯笼与祭鼓", {}),
"JAPANESEOASE": ("日本绿洲", "teal", "grass", ["temple", "bamboo", "stone_lantern", "sakura"], ["petals", "mist"], "竹林、寺院与风铃水声交织的绿洲", {}),
"LAUNDROMAT": ("自助洗衣店", "cool_in", "tiles", ["washer", "washer", "lamp", "window"], ["dust"], "深夜自助洗衣店：滚筒旋转与霓虹", {}),
"TORLEY4": ("加载中", "violet", "metal", ["screen", "cassette", "rings", "skyline"], ["spark"], "复古加载界面般的电子节拍与闪光", {}),
"MEADOW": ("草原", "day", "grass", ["tree", "flower", "reed", "bridge", "birds"], ["petals", "mist"], "开阔草甸：溪流、野花、鸟鸣与黑鸟", {"water": True}),
"MINSTREL": ("忧伤吟游诗人", "sepia", "dirt", ["house", "fountain", "bare", "stall"], ["leaves"], "黄昏小镇里的诗句、喷泉与破碎的心", {}),
"RPGVILLAGE": ("中世纪村庄", "day", "grass", ["house", "mill", "stall", "tower", "tree"], ["leaves", "dust"], "水车、集市、铁匠铺与婚礼钟声", {"water": True}),
"PURI": ("归乡", "dusk", "grass", ["tree", "house", "bamboo", "lantern", "birds"], ["fireflies", "leaves"], "暮色中还乡：竹笛、森林摇篮曲", {}),
"MEDITERRANEAN": ("地中海花园", "sea", "grass", ["cypress", "house", "tree", "stone_lantern", "flower"], ["leaves", "birds"], "白墙蓝海、柏树与橄榄树的地中海庭院", {"water": True}),
"OUDUK": ("所罗门之梦", "starry", "sand", ["dune", "tent", "palm", "campfire"], ["sand", "spark"], "星空沙漠里的乌德琴与所罗门之梦", {}),
"NEUROMOD": ("耳鸣调节", "violet", "metal", ["rings", "crystal", "eclipse", "monument"], ["spark"], "紫蓝脉冲声场：神经调节与耳鸣缓解", {}),
"NZ": ("新西兰", "teal", "grass", ["mountain", "fern", "tree", "reed", "birds"], ["mist", "bubbles"], "长白云之乡：湖畔雪山、蕨林与鸟鸣", {"water": True}),
"GONGBARRY": ("青铜圣殿", "dusk", "stone", ["gong", "whale", "stone_lantern", "crystal"], ["fireflies", "mist"], "青铜大锣、颂钵与海下的鲸歌", {"water": True}),
"FOREST6": ("林地回声", "rain", "grass", ["tent", "tree", "drum", "rock"], ["rain", "mist"], "雨中森林湖泊、帐篷与鼓声回声", {}),
"NORTHERN": ("北极光", "aurora", "snow", ["pine", "crystal", "lantern", "bare"], ["snow", "spark"], "极光下的雪原：冷夜、磁场与漂浮粒子", {}),
"NOTWHITE": ("褐白噪音", "sepia", "stone", ["planet", "rings", "monument", "rocket"], ["spark", "dust"], "褐色的星际噪声：太阳风与太空舱", {}),
"OBLIVION": ("遗忘之境", "space", "stone", ["monument", "eclipse", "ruin", "crystal"], ["mist", "spark"], "星辰熄灭的虚空：遗忘、失忆与次声", {}),
"ICELANDICSHORE": ("冰岛海岸", "moonlit", "stone", ["rock", "lighthouse", "ruin", "iceberg"], ["mist", "rain"], "黑沙滩、玄武岩崖与钻石冰沙", {"water": True}),
"TAPE": ("磁带回忆", "sepia", "wood", ["cassette", "gramophone", "lamp", "chair"], ["dust"], "空白磁带、旧卷盘与尘埃里的回忆", {}),
"OFFICE": ("安静办公室", "cool_in", "tiles", ["desk", "chair", "plant", "window", "rack"], ["dust"], "深夜办公室：空调、机箱与键盘声", {}),
"ORCHESTRON": ("管弦幻音", "warm_in", "wood", ["piano", "gong", "drum", "lamp"], ["dust"], "弦乐、铜管与悬疑气氛的管弦幻音", {}),
"WHITEORGANIC": ("有机白噪音", "mint", "grass", ["tree", "reed", "rock", "birds"], ["rain", "mist"], "风与雨穿过草木的有机白噪音", {}),
"OSMOSIS": ("渗透", "pink", "stone", ["jelly", "crystal", "rings", "flower"], ["bubbles", "petals"], "粉蓝交融的漂浮感：哼唱与水晶般透明", {}),
"NAGLE": ("放松一下", "sunset", "sand", ["palm", "sailboat", "rock", "lantern"], ["leaves", "bubbles"], "落日海滩与棕榈：轻快放松的迷幻律动", {"water": True}),
"POLTERGEIST": ("吵闹鬼", "night", "dirt", ["haunted_house", "bare", "lantern", "ruin"], ["spark", "mist"], "阴森老宅：低鸣、撞击与偏执幻听", {"accent": "#7fe07f"}),
"POLYRHYTHM": ("复节奏", "night", "dirt", ["drum", "campfire", "totem", "drum"], ["embers"], "篝火旁的部落鼓阵：3对2、8对6的复节奏", {"accent": "#ff9a4a"}),
"FOREST": ("原始森林", "teal", "grass", ["big_tree", "fern", "reed", "rock", "birds"], ["fireflies", "mist"], "原始森林：唱歌的树、溪流与冰雹", {"water": True}),
"BINAURALPURE": ("双耳谐波", "space", "stone", ["rings", "crystal", "eclipse", "lantern"], ["spark"], "纯粹的双耳谐波：奇次、偶次与全谐波", {}),
"RAILROAD": ("铁路", "dusk", "stone", ["train", "rail", "signal", "streetlamp", "skyline"], ["dust"], "铁轨、枕木、货运车厢与夜班列车", {}),
"RAIN": ("雨声", "rain", "grass", ["house", "tree", "reed", "rock"], ["rain", "mist"], "门廊、叶片与丛林小屋外的各种雨", {}),
"RAMASUNDAR": ("来自印度", "golden", "stone", ["spire", "tree", "stone_lantern", "pier"], ["petals", "fireflies"], "恒河边的巴赞、坦布拉与街头乐手", {"water": True}),
"DECOCK2": ("丝绸之路", "golden", "sand", ["yurt", "camel", "dune", "campfire"], ["sand", "dust"], "丝路驼铃、毡房与远方的修道院", {}),
"RHODES": ("罗兹电钢琴", "cool_in", "wood", ["piano", "lamp", "window", "chair"], ["dust"], "夜色里的罗兹电钢琴：清脆音头与回声", {}),
"RIIKKA": ("橡树之歌", "mint", "grass", ["oak", "flower", "bush", "birds"], ["petals", "fireflies"], "一棵大橡树的根、干、叶与春天", {}),
"NYP": ("纽约鸽群", "day", "road", ["skyline", "streetlamp", "birds", "car"], ["dust"], "纽约街头的鸽群、车流与城市夜曲", {}),
"SENEGAL": ("塞内加尔小镇", "day", "sand", ["palm", "stall", "house", "sailboat", "birds"], ["leaves"], "大西洋岸边的小镇：集市、学校与夜晚", {"water": True}),
"SHERBROOKE": ("舍布鲁克街", "dawn", "road", ["house", "signal", "streetlamp", "tree", "birds"], ["leaves"], "街角红灯、车流与麻雀的清晨", {}),
"SHRUTI": ("手风琴箱", "golden", "stone", ["shrine", "tree", "stone_lantern", "flower"], ["petals"], "印度手风琴箱持续的和声与音阶", {}),
"BOWLS": ("颂钵", "dawn", "stone", ["gong", "prayer_flags", "mountain", "buddha"], ["mist", "snow"], "喜马拉雅的颂钵、碰铃与歌唱玻璃", {}),
"SLEEPINGDRAGON": ("沉睡的龙", "moonlit", "stone", ["dragon", "monument", "lantern", "crystal"], ["fireflies", "mist"], "月光下盘踞沉睡的巨龙与阴阳低吟", {}),
"SOLFEGGIO": ("频率音阶", "space", "stone", ["rings", "crystal", "monument", "eclipse"], ["spark"], "索尔费吉奥神圣音阶与意识扩展", {}),
"SPACEWHITE": ("白色微光", "white", "snow", ["crystal", "bare", "lantern", "rings"], ["snow", "spark"], "雪白微光里的闪烁噪声与耳朵重置", {}),
"SPACESHIP": ("曲速航行", "space", "metal", ["rocket", "planet", "rings", "eclipse"], ["streaks"], "曲速航行：舰桥、引擎室与星轨飞逝", {}),
"SPRINGWALK": ("春日漫步", "day", "grass", ["sakura", "flower", "bridge", "tree", "birds"], ["petals"], "从清晨到黄昏的春日漫步：花、河与小径", {"water": True}),
"SAILBOAT": ("抛锚", "sea", "stone", ["sailboat", "pier", "lighthouse", "rock"], ["bubbles"], "停泊的帆船：海面轻晃、吱呀声与雷暴", {"water": True}),
"STALACTITES": ("洞穴钟声", "cave", "stone", ["gong", "crystal", "stalagmite", "crystal"], ["mist", "bubbles"], "钟乳石洞里的钟声、钟琴与洞穴大锣", {}),
"STEELMILL": ("钢厂", "red", "metal", ["factory", "gear", "crane", "rack"], ["embers"], "钢厂车间：热轧、冷轧与飞溅钢花", {"shake": 0.2}),
"STORM": ("暴风雨", "storm", "grass", ["house", "tree", "reed", "rock"], ["rain"], "门廊前的暴风雨：狂风、雷声与骤雨", {"lightning": True}),
"TANPURA": ("坦布拉琴", "dawn", "stone", ["spire", "tree", "stone_lantern", "flower"], ["petals", "mist"], "恒河晨祭的坦布拉持续低鸣", {"water": True}),
"THROAT": ("西藏唱诵", "moonlit", "snow", ["temple", "prayer_flags", "mountain", "buddha"], ["snow", "mist"], "雪山寺院里的泛音唱诵与法号", {}),
"TIBET": ("藏地之灵", "golden", "snow", ["temple", "prayer_flags", "mountain", "gong"], ["snow", "mist"], "金色雪域：祈福、风铃与缓慢鼓点", {}),
"RAIN4": ("铁皮屋顶雨", "rain", "grass", ["house", "tree", "reed", "rock"], ["rain", "mist"], "雨打铁皮屋顶：清脆、绵长与低闷", {}),
"RAVVAST": ("朝圣者", "dawn", "grass", ["church", "ruin", "stone_lantern", "tree"], ["mist", "birds"], "朝圣之路上的卡农、风琴与行人", {}),
"ULTRASONIC": ("夏夜", "night", "grass", ["house", "tree", "reed", "rock"], ["fireflies", "bats"], "夏夜星空、蝙蝠超声与安静村庄", {}),
"WET": ("湿沥青", "rain", "road", ["skyline", "streetlamp", "car", "signal"], ["rain"], "雨后湿亮的城市街道与车灯反光", {}),
"OFFICE2": ("复古办公室", "sepia", "wood", ["desk", "rack", "lamp", "window", "clock"], ["dust"], "老式办公室：打字机、纸张与同事闲聊", {}),
"CORINNE": ("森林之声", "mint", "grass", ["tree", "bridge", "fern", "reed", "waterfall"], ["petals", "mist"], "林间溪水、仙女低语与春日小径", {"water": True}),
"WATERFALL2": ("瀑布", "teal", "stone", ["waterfall", "rock", "tree", "bridge"], ["mist", "rain"], "奔腾而下的瀑布：远近、水雾与虹光", {"water": True}),
"WHITE": ("白噪音", "white", "snow", ["monument", "crystal", "lantern", "rock"], ["snow", "dust"], "纯净白噪音与粉、褐、归零的基础色调", {}),
"RAIN2": ("白雨", "rain", "grass", ["tree", "reed", "rock", "lantern"], ["rain"], "温柔细雨落在草叶与屋檐上", {}),
"IRISHCOAST": ("爱尔兰海岸", "teal", "grass", ["house", "lighthouse", "rock", "tree"], ["rain", "mist"], "翠绿悬崖、海浪、咸风与爱尔兰夏雨", {"water": True}),
"WINDCHIMES": ("庙宇风铃", "dusk", "stone", ["temple", "gong", "prayer_flags", "bamboo"], ["petals", "spark"], "巴厘与藏地庙宇的风铃、铜锣和钟琴", {}),
"WINTER": ("冬日漫步", "white", "snow", ["pine", "cabin", "bare", "birds"], ["snow", "mist"], "雪林、乌鸦、解冻溪流与冬日寒风", {}),
"CINEMATIC2": ("世界之外", "starry", "dirt", ["campfire", "monument", "mountain", "totem"], ["embers", "mist"], "篝火、远山、萨满鼓与迷雾之外的洪荒", {"accent": "#ff8a4a"}),
"XENOBIOTA": ("异星生物", "violet", "grass", ["mushroom", "crystal", "jelly", "monument"], ["fireflies", "spark"], "异星生态：奇异菌林、发光晶体与夜之合唱", {"accent": "#c46cff"}),
}

CN5 = {"Meditation Room": "冥想室", "White": "白色", "Pink": "粉色", "Brown": "棕色", "Zeroed": "归零"}


def main():
    missing = [d for d in T if not os.path.isfile(os.path.join(CFG, ""))]  # noop
    by_dir = {}
    for fn in sorted(os.listdir(CFG)):
        if not fn.endswith(".js"):
            continue
        txt = open(os.path.join(CFG, fn), encoding="utf-8", errors="replace").read()
        g = json.loads(re.search(r"window\.G\s*=\s*(\{.*\})\s*;?\s*$", txt, re.S).group(1))
        by_dir[g["dir"]] = g
    remaining = [d for d in by_dir if d not in DONE]
    assert set(remaining) == set(T.keys()), ("theme mismatch", set(remaining) ^ set(T.keys()))
    print("remaining:", len(remaining))
    index = []
    n_json = n_copy = 0
    for d in remaining:
        g = by_dir[d]
        cn, sky, ground, props, ambient, desc, extra = T[d]
        presets = [{"n": p["n"], "v": p["v"]} for p in g["presets"]]
        segs = []
        for p in presets:
            segs.append({"en": p["n"], "cn": CN5.get(p["n"], p["n"])})
        audio = {
            "name": g["name"], "dir": d, "labels": g.get("labels", []),
            "presets": presets, "default": g.get("default", presets[0]["v"]),
            "a": ["res://audio/%s/%s" % (d, os.path.basename(x)) for x in g["a"]],
            "b": ["res://audio/%s/%s" % (d, os.path.basename(x)) for x in g["b"]],
        }
        world = {"sky": sky, "ground": ground, "props": props, "ambient": ambient}
        world.update(extra)
        obj = {"id": d.lower(), "title": g["name"], "title_cn": cn, "segs": segs, "world": world, "audio": audio}
        sid = d.lower()
        with open(os.path.join(GAME, "data", "nw_%s.json" % sid), "w", encoding="utf-8") as f:
            json.dump(obj, f, ensure_ascii=False, separators=(",", ":"))
        n_json += 1
        # 音频目录
        src = os.path.join(ROOT, "audio", d)
        dst = os.path.join(GAME, "audio", d)
        if not os.path.isdir(dst):
            shutil.copytree(src, dst)
            n_copy += 1
        # 场景文件：根节点带 metadata/cfg
        tscn = (
            '[gd_scene load_steps=2 format=3]\n\n'
            '[ext_resource type="Script" path="res://scripts/nw_main.gd" id="1_nw"]\n\n'
            '[node name="NW_%s" type="Node2D"]\n'
            'script = ExtResource("1_nw")\n'
            'metadata/cfg = "res://data/nw_%s.json"\n' % (d, sid)
        )
        with open(os.path.join(GAME, "nw_%s.tscn" % sid), "w", encoding="utf-8") as f:
            f.write(tscn)
        nseg = len(segs)
        index.append({"title": "%s · %s" % (g["name"], cn), "desc": "%s；路分 %d 段" % (desc, nseg), "scene": "res://nw_%s.tscn" % sid})
    with open(os.path.join(GAME, "data", "nw_index.json"), "w", encoding="utf-8") as f:
        json.dump(index, f, ensure_ascii=False, indent=0)
    print("json:", n_json, "audio copied:", n_copy, "index:", len(index))


if __name__ == "__main__":
    main()