#include "AppHdr.h"
#include "zh-ui.h"

#include <algorithm>
#include <cctype>
#include <cstdarg>
#include <cstdio>
#include <fstream>
#include <functional>
#include <unordered_map>
#include <unordered_set>
#include <vector>

#include "files.h"
#include "options.h"
#include "stringutil.h"
#include "syscalls.h"
#ifdef __ANDROID__
#include <android/log.h>
#endif

static bool zh_ext_lookup_exact(const string &s, string &out);
static bool zh_ext_match_pattern(const string &s, string &out);
static string zh_ext_replace_entities_in_line(const string &s);
static void _cleanup_zh_residuals(string &s);

bool zh_ui_active()
{
    return Options.language == lang_t::ZH;
}

namespace {

static bool _has_translatable_ascii(const string &s)
{
    bool in_tag = false;
    int run = 0;
    for (char c : s)
    {
        if (c == '<') { in_tag = true; run = 0; continue; }
        if (c == '>') { in_tag = false; run = 0; continue; }
        if (in_tag) continue;
        unsigned char u = static_cast<unsigned char>(c);
        if ((u >= 'a' && u <= 'z') || (u >= 'A' && u <= 'Z'))
        {
            if (++run >= 2)
                return true;
        }
        else
            run = 0;
    }
    return false;
}

static bool _starts_with(const string &s, const char *prefix)
{
    const size_t n = strlen(prefix);
    return s.size() >= n && s.compare(0, n, prefix) == 0;
}

static bool _ends_with(const string &s, const char *suffix)
{
    const size_t n = strlen(suffix);
    return s.size() >= n && s.compare(s.size() - n, n, suffix) == 0;
}

static void _replace_all(string &s, const char *from, const char *to)
{
    const size_t from_len = strlen(from);
    if (from_len == 0)
        return;
    const size_t to_len = strlen(to);
    size_t pos = 0;
    while ((pos = s.find(from, pos)) != string::npos)
    {
        s.replace(pos, from_len, to);
        pos += to_len;
    }
}

static bool _is_ascii_word_char(char c)
{
    unsigned char u = static_cast<unsigned char>(c);
    return (u >= 'a' && u <= 'z') || (u >= 'A' && u <= 'Z')
           || (u >= '0' && u <= '9') || u == '_' || u == '\'';
}

static bool _inside_markup_tag(const string &s, size_t pos)
{
    for (size_t i = pos; i > 0; --i)
    {
        char c = s[i - 1];
        if (c == '>')
            return false;
        if (c == '<')
            return true;
    }
    return false;
}

// Replace whole ASCII words/phrases (case-sensitive) without mangling substrings or <colour> tags.
static void _replace_word(string &s, const char *from, const char *to)
{
    const size_t from_len = strlen(from);
    if (from_len == 0)
        return;
    const size_t to_len = strlen(to);
    size_t pos = 0;
    while ((pos = s.find(from, pos)) != string::npos)
    {
        bool left_ok = (pos == 0) || !_is_ascii_word_char(s[pos - 1]);
        bool right_ok = (pos + from_len >= s.size()) || !_is_ascii_word_char(s[pos + from_len]);
        if (left_ok && right_ok && !_inside_markup_tag(s, pos))
        {
            s.replace(pos, from_len, to);
            pos += to_len;
        }
        else
            pos += from_len;
    }
}

static const unordered_map<string, string> &_exact_ui_map()
{
    static const unordered_map<string, string> m = {
        // Startup & main menu
        {"Enter your name:", "输入角色名："},
        {"Choices:", "游戏模式："},
        {"Saved games:", "已有存档："},
        {"New Game", "开始新游戏"},
        {"Dungeon Crawl", "地牢爬行（标准模式）"},
        {"Choose Game Seed", "自定义种子模式"},
        {"Tutorial for Dungeon Crawl", "新手教程"},
        {"Hints Mode for Dungeon Crawl", "提示模式"},
        {"Dungeon Descent", "无尽深渊模式"},
        {"Dungeon Sprint", "地牢冲刺模式"},
        {"Instructions", "游戏说明与帮助"},
        {"The Arena", "竞技场观战"},
        {"High Scores", "高分榜"},
        {"Dungeon Crawl: The main game: full of monsters, items, gods and danger!",
         "地牢爬行：标准主模式，充满怪物、宝物、神明与未知危险！"},
        {"Play with a chosen custom dungeon seed.",
         "使用指定的自定义地牢种子开始游戏。"},
        {"Tutorial that covers the basics of Dungeon Crawl survival.",
         "新手教学模式，带你掌握地牢探索与生存的基础操作。"},
        {"A mostly normal game that provides more advanced hints than the tutorial.",
         "接近标准模式的玩法，并在冒险途中提供比教程更深入的进阶提示。"},
        {"Mode with a branching, one-way path through the Dungeon.",
         "单向分支路线模式，一路深入地牢无法回头。"},
        {"Hard, fixed single level game mode.",
         "高难度固定单层挑战模式。"},
        {"Help menu.", "查看游戏帮助与操作说明菜单。"},
        {"Pit computer controlled teams versus each other!",
         "让电脑控制的怪物小队在竞技场中相互厮杀观战！"},
        {"View the high score list.", "查看历史冒险记录与高分榜。"},
        {"view rc file information and log", "查看配置文件信息与日志"},
        {" view rc file information and log", " 查看配置文件信息与日志"},
        {"Errors during initialization!", "初始化过程中发生错误！"},
        {"Loading maps...", "正在加载地图..."},
        {"Loading maps", "正在加载地图"},
        {"Loading databases...", "正在加载数据库……"},
        {"Loading spells and features...", "正在加载法术与地形..."},
        {"Loading...", "正在加载..."},
        {"Loading complete, press any key to start.", "加载完成，按任意键开始。"},
        {"Save game and return to main menu?", "保存游戏并返回主菜单？"},
        {"Save game and exit?", "保存游戏并退出？"},
        {"Mipmap Setup: skipped, not supported in this build configuration.", "贴图渐远：当前构建配置已跳过。"},

        // Custom Seed screen
        {"Choose 0 for a random seed. [Tab]/[Shift-Tab] to cycle input focus.\n",
         "输入 0 使用随机种子。按 [Tab]/[Shift-Tab] 切换焦点。\n"},
        {"Choose 0 for a random seed. [Tab]/[Shift-Tab] to cycle input focus.",
         "输入 0 使用随机种子。按 [Tab]/[Shift-Tab] 切换焦点。"},
        {"Seed: ", "种子："},
        {"Seed:", "种子："},
        {"[-] Clear", "[-] 清空"},
        {"[d] Today's daily seed", "[d] 今日每日种子"},
        {"Fully pregenerate the dungeon", "完整预生成整个地牢"},
        {"[Enter] Begin!", "[Enter] 开始游戏！"},
        {"\nPress [p] or [ctrl-v] to paste a seed from the clipboard\n"
         "(overwriting the current value).\n\n"
         "The seed will determine the dungeon layout, monsters, and items\n"
         "that you discover, relative to this version of crawl. Upgrading\n"
         "mid-game may affect seeding. (See the manual for more details.)\n",
         "\n按 [p] 或 [ctrl-v] 从剪贴板粘贴种子（将覆盖当前值）。\n\n"
         "种子决定你在当前版本中遇到的地牢布局、怪物与物品。\n"
         "中途升级游戏版本可能会影响生成结果。（详见游戏手册。）\n"},

        // Hints Mode selection
        {"Welcome!", "欢迎！"},
        {"Welcome!\n", "欢迎！\n"},
        {"You can be:", "你可以选择以下推荐角色："},
        {"* - Random hints mode character", "* - 随机提示模式角色"},
        {"(Melee oriented character with divine support)", "（带神明助力的近战角色）"},
        {"(Magic oriented character)", "（魔法输出型角色）"},
        {"(Ranged fighter)", "（远程射手型角色）"},

        // Tutorial & Sprint selection
        {"Welcome.", "欢迎。"},
        {"Welcome.\n", "欢迎。\n"},
        {"You have a choice of lessons:", "请选择一节教程课程："},
        {"\nYou have a choice of lessons:", "\n请选择一节教程课程："},
        {"You have a choice of maps:", "请选择一张挑战地图："},
        {"\nYou have a choice of maps:", "\n请选择一张挑战地图："},
        {"a - Lesson 1: Movement and Exploration", "a - 第 1 课：移动与探索"},
        {"b - Lesson 2: Monsters and Combat", "b - 第 2 课：怪物与战斗"},
        {"c - Lesson 3: Items and Inventory", "c - 第 3 课：物品与背包"},
        {"d - Lesson 4: Magic and Spellcasting", "d - 第 4 课：魔法与施法"},
        {"e - Lesson 5: Gods and Divine Abilities", "e - 第 5 课：神明与神力"},
        {"Lesson 1: Movement and Exploration", "第 1 课：移动与探索"},
        {"Lesson 2: Monsters and Combat", "第 2 课：怪物与战斗"},
        {"Lesson 3: Items and Inventory", "第 3 课：物品与背包"},
        {"Lesson 4: Magic and Spellcasting", "第 4 课：魔法与施法"},
        {"Lesson 5: Gods and Divine Abilities", "第 5 课：神明与神力"},

        // Character creation & naming
        {"What is your name today? ", "今天你想叫什么名字？"},
        {"What is your name today?", "今天你想叫什么名字？"},
        {"Esc - Quit", "Esc - 返回"},
        {"* - Random name", "* - 随机起名"},
        {"Enter - Begin!", "Enter - 开始！"},
        {"That's a silly name!", "这个名字无效！"},
        {"You have an existing game under this name; really overwrite? [Y/n]",
         "该名称已有存档，确定要覆盖吗？[Y/n]"},
        {" Please select your ", " 请选择你的"},
        {" Please select your species.", " 请选择你的种族。"},
        {" Please select your background.", " 请选择你的职业背景。"},
        {" Please select your weapon.", " 请选择你的初始武器。"},
        {"Please select your species.", "请选择你的种族。"},
        {"Please select your background.", "请选择你的职业背景。"},
        {"Please select your weapon.", "请选择你的初始武器。"},
        {"species.", "种族。"},
        {"background.", "职业背景。"},
        {"weapon.", "初始武器。"},
        {" You have a choice of weapons:", " 请选择初始武器："},
        {"You have a choice of weapons:", "请选择初始武器："},
        {"You have a choice of weapons.", "请选择初始武器："},
        {"+ - Recommended random choice", "+ - 随机推荐选项"},
        {"+ - Recommended species", "+ - 推荐种族"},
        {"+ - Recommended background", "+ - 推荐职业"},
        {"# - Recommended character", "# - 推荐组合"},
        {"! - Random character", "! - 随机角色"},
        {"Space - Pick background first", "Space - 先选职业背景"},
        {"Space - Pick species first", "Space - 先选种族"},
        {"Picks a random recommended weapon", "随机选择一把推荐武器"},
        {"Picks a random viable character from your current choices", "从当前可选方案中随机生成合适角色"},
        {"* - Random species", "* - 随机种族"},
        {"* - Random background", "* - 随机职业"},
        {"* - Random weapon", "* - 随机武器"},
        {"* - Random map", "* - 随机地图"},
        {"* - Random character", "* - 随机角色"},
        {"Picks a random species", "随机选择一个种族"},
        {"Picks a random background", "随机选择一个职业背景"},
        {"Picks a random sprint map", "随机选择一张冲刺地图"},
        {"% - List aptitudes", "% - 查看种族资质表"},
        {"Lists the numerical skill train aptitudes for all races", "查看所有种族的技能修炼资质数值"},
        {"? - Help", "? - 帮助说明"},
        {"Opens the help screen", "打开游戏帮助界面"},
        {"Space - Change background", "Space - 改选职业背景"},
        {"Space - Change species", "Space - 改选种族"},
        {"Bksp - Return to character menu", "退格 - 返回角色选择"},
        {"Lets you return back to Character choice menu", "返回角色创建菜单"},
        {"Select your old weapon", "沿用上次选择的武器"},
        {"Select your previous sprint map and character", "沿用上次冲刺地图与角色"},
        {"Tab - Repeat last game", "Tab - 重复上一局配置"},

        // Species & background groups
        {"Simple", "入门推荐"},
        {"Intermediate", "进阶种族"},
        {"Advanced", "高难种族"},
        {"Warrior", "近战系"},
        {"Zealot", "狂信系"},
        {"Warrior-mage", "魔武双修"},
        {"Mage", "法师系"},
        {"Adventurer", "冒险系"},

        // Species names
        {"Human", "人类"},
        {"Minotaur", "牛头人"},
        {"Merfolk", "人鱼"},
        {"Gargoyle", "石像鬼"},
        {"Mountain Dwarf", "山地矮人"},
        {"Draconian", "龙裔"},
        {"Troll", "巨魔"},
        {"Deep Elf", "暗精灵"},
        {"Armataur", "铠甲半人马"},
        {"Gnoll", "豺狼人"},
        {"Coglin", "齿轮地精"},
        {"Vine Stalker", "藤蔓潜行者"},
        {"Poltergeist", "骚灵"},
        {"Barachi", "蛙人"},
        {"Oni", "鬼族"},
        {"Tengu", "天狗"},
        {"Spriggan", "树精"},
        {"Kobold", "狗头人"},
        {"Revenant", "亡灵骑士"},
        {"Demigod", "半神"},
        {"Formicid", "蚁人"},
        {"Naga", "娜迦"},
        {"Octopode", "章鱼人"},
        {"Djinni", "灯神"},
        {"Djinn", "灯神"},
        {"Mummy", "木乃伊"},
        {"Felid", "猫灵"},
        {"Demonspawn", "魔裔"},
        {"Vampire", "吸血鬼"},
        {"Ghoul", "食尸鬼"},
        {"Gale Centaur", "疾风半人马"},

        // Background names
        {"Fighter", "战士"},
        {"Gladiator", "角斗士"},
        {"Monk", "武僧"},
        {"Hunter", "猎人"},
        {"Brigand", "强盗"},
        {"Berserker", "狂战士"},
        {"Cinder Acolyte", "灰烬侍僧"},
        {"Chaos Knight", "混沌骑士"},
        {"Artificer", "巧匠"},
        {"Shapeshifter", "变形者"},
        {"Wanderer", "流浪者"},
        {"Delver", "潜探者"},
        {"Warper", "空间术士"},
        {"Hexslinger", "诅咒射手"},
        {"Enchanter", "附魔师"},
        {"Reaver", "掠夺者"},
        {"Hedge Wizard", "荒野巫师"},
        {"Conjurer", "咒术师"},
        {"Summoner", "召唤师"},
        {"Necromancer", "死灵法师"},
        {"Forgewright", "锻造师"},
        {"Fire Elementalist", "火元素师"},
        {"Ice Elementalist", "冰元素师"},
        {"Air Elementalist", "风元素师"},
        {"Earth Elementalist", "土元素师"},
        {"Alchemist", "炼金术士"},

        // Inventory & menu headers
        {"Armour", "护甲"},
        {"Weapons", "武器"},
        {"Hand Weapons", "手持武器"},
        {"Jewellery", "饰品"},
        {"Rings", "戒指"},
        {"Amulets", "护身符"},
        {"Potions", "药水"},
        {"Scrolls", "卷轴"},
        {"Wands", "魔杖"},
        {"Evocables", "可激发物品"},
        {"Missiles", "投射物"},
        {"Talismans", "护符"},
        {"Books", "法术书"},
        {"Books (unreadable)", "法术书（不可读）"},
        {"Orb of Zot", "佐特宝珠"},
        {"Miscellaneous", "杂项"},
        {"Consumables", "消耗品"},
        {"Gear", "装备"},
        {"Inventory", "背包"},
        {"Spells", "法术"},
        {"Abilities", "能力"},
        {"Skills", "技能"},
        {"Commands", "命令"},
        {"Monsters", "怪物"},
        {"Nothing wielded", "空手"},
        {"Nothing quivered", "未备箭"},
        {"--more--", "--更多--"},
        {"Frequently Asked Questions", "常见问题解答（FAQ）"},
        {"No high scores yet.", "暂无高分记录。"},

        // Skill menu headers & modes
        {"     Skill", "     技能"},
        {"Skill", "技能"},
        {"Level", "等级"},
        {"Apt", "资质"},
        {"Apt ", "资质"},
        {"<blue>Apt </blue>", "<blue>资质</blue>"},
        {"Train", "训练"},
        {"Target", "目标"},
        {"Progr", "进度"},
        {"Points", "经验"},
        {"Cost", "开销"},
        {"> New", "> 预计"},
        {"Manual", "手动"},
        {"Auto", "自动"},
        {"[?] Help", "[?] 帮助"},
        {"[!] training|cost", "[!] 训练|开销"},
        {"[!] cost|training", "[!] 开销|训练"},
        {"[!] target|cost", "[!] 目标|开销"},
        {"[!] target|training", "[!] 目标|训练"},
        {"[!] progress|cost", "[!] 进度|开销"},
        {"top", "顶部"},
        {"bottom", "底部"},
        {"more", "更多"},

        // Help & Command menu entries
        {"wait a turn (also s, Del)", "原地等待一回合（也可按 s、Del）"},
        {"rest and long wait; stops when", "休息恢复生命与魔力"},
        {"auto-explore", "自动探索本层"},
        {"interlevel travel", "跨层快速寻路"},
        {"Find items", "搜索已发现物品"},
        {"set Waypoint", "设置路径点"},
        {"cast spell, abort without targets", "施放法术（无目标时取消）"},
        {"cast spell, no matter what", "强制施放法术"},
        {"list all memorised spells", "查看已记忆的法术列表"},
        {"Memorise a spell from your library", "从法术库中记忆新法术"},
        {"re-do previous command", "重复上一条命令"},
        {"repeat next command # of times", "连续重复执行下一条命令"},
        {"game menu", "打开游戏菜单"},
        {"show Previous messages", "查看历史消息记录"},
        {"Redraw screen", "重绘画面"},
        {"Clear main and level maps", "清理地图缓存"},
        {"quick add macro", "快速添加宏快捷键"},
        {"edit macros", "编辑宏设置"},
        {"annotate the dungeon level", "为当前楼层添加备注"},
        {"dump character to file", "导出角色档案到墓志铭"},
        {"reassign inventory/spell letters", "调整背包/法术字母槽位"},
        {"edit player doll", "自定义角色外观"},
        {"read messages (online play only)", "读取消息（仅在线模式）"},
        {"Save game and exit", "保存游戏并退出"},
        {"Save game and exit?", "保存游戏并退出？"},
        {"Save and exit without query", "不询问直接保存并退出"},
        {"Abandon the current character", "放弃当前角色"},
        {"display character status", "查看角色当前状态"},
        {"show skill screen", "打开技能训练界面"},
        {"character overview", "查看角色综合属性"},

        // Quit / prompt messages
        {"Are you sure you want to abandon this character and return to the main menu?",
         "确定要放弃当前角色并返回主菜单吗？"},
        {"Really quit?", "确定放弃本局游戏吗？"},
        {"Really quit? (Enter \"yes\" to confirm)", "确定放弃本局？请输入 \"yes\" 确认"},
        {"Press any key to continue...", "按任意键继续..."},
        {"Press ? for a list of commands and other information.",
         "按 ? 查看命令列表与游戏帮助。"},
        {"Okay, then.", "好的，已取消。"},
        {"Unknown command.", "未知命令。"},
        {"Saving game... please wait.", "正在保存游戏，请稍候..."},
        {"Done exploring.", "本层已探索完毕。"},
        {"Done waiting.", "休息结束。"},
        {"Partly explored, can't reach some places.", "已部分探索，有区域暂时无法到达。"},
        {"You can't go there.", "无法前往该位置。"},
        {"There is nothing here to pick up.", "脚下没有可拾取的物品。"},
        {"You aren't carrying anything.", "你的背包空空如也。"},
        {"You don't know any spells.", "你目前尚未学会任何法术。"},
        {"Sorry, you're not good enough to have a special ability.",
         "你目前尚未掌握任何特殊能力。"},
        {"You are not currently worshipping any god.", "你目前尚未信仰任何神明。"},
        {"You cannot rest here.", "你无法在这里休息。"},
        {"HP restored.", "生命值已恢复。"},
        {"Magic restored.", "魔力值已恢复。"},
        {"HP and magic restored.", "生命值与魔力值均已恢复。"},
        {"You die...", "你阵亡了……"},
        {"Cleared.", "已清除。"},
        {"No reachable unexplored terrain.", "没有可到达的未探索区域。"},
        {"You can't see any monsters.", "视野内没有发现怪物。"},
        {"No target in view!", "视野内没有可攻击的目标！"},
        {"You feel a bit safer.", "你感觉稍微安全了些。"},
        {"There are no stairs leading down here.", "这里没有向下的楼梯。"},
        {"There are no stairs leading up here.", "这里没有向上的楼梯。"},
        {"You can't go down here!", "你无法从这里下楼！"},
        {"You can't go up here!", "你无法从这里上楼！"},

        // Common description lines
        {"Your EV would remain unchanged.", "你的闪避值（EV）将保持不变。"},
        {"Your AC would remain unchanged.", "你的护甲值（AC）将保持不变。"},
        {"Your SH would remain unchanged.", "你的格挡值（SH）将保持不变。"},
        {"If you take off this armour:", "如果脱下这件护甲："},
        {"If you wear this armour:", "如果穿上这件护甲："},
        {"If you wield this weapon:", "如果装备这把武器："},
        {"(u)nwield, (d)rop, (=)adjust, or (i)nscribe.", "(u)卸下、(d)丢弃、(=)调整槽位，或 (i)铭刻备注。"},
        {"(w)ield, (d)rop, (=)adjust, or (i)nscribe.", "(w)装备、(d)丢弃、(=)调整槽位，或 (i)铭刻备注。"},
        {"(t)ake off, (d)rop, (=)adjust, or (i)nscribe.", "(t)脱下、(d)丢弃、(=)调整槽位，或 (i)铭刻备注。"},
        {"(w)ear, (d)rop, (=)adjust, or (i)nscribe.", "(w)穿戴、(d)丢弃、(=)调整槽位，或 (i)铭刻备注。"},
        {"(q)uaff, (d)rop, (=)adjust, or (i)nscribe.", "(q)饮用、(d)丢弃、(=)调整槽位，或 (i)铭刻备注。"},
        {"(r)ead, (d)rop, (=)adjust, or (i)nscribe.", "(r)阅读、(d)丢弃、(=)调整槽位，或 (i)铭刻备注。"},
        {"(P)ut on, (d)rop, (=)adjust, or (i)nscribe.", "(P)佩戴、(d)丢弃、(=)调整槽位，或 (i)铭刻备注。"},
        {"(R)emove, (d)rop, (=)adjust, or (i)nscribe.", "(R)摘下、(d)丢弃、(=)调整槽位，或 (i)铭刻备注。"},
        {"(v)oke, (d)rop, (=)adjust, or (i)nscribe.", "(v)激发、(d)丢弃、(=)调整槽位，或 (i)铭刻备注。"},
        {"(f)ire, (Q)uiver, (d)rop, (=)adjust, or (i)nscribe.", "(f)发射、(Q)备箭、(d)丢弃、(=)调整槽位，或 (i)铭刻备注。"},
        {"(d)rop, (=)adjust, or (i)nscribe.", "(d)丢弃、(=)调整槽位，或 (i)铭刻备注。"},
        {"(t)ake off, (d)rop, or (=)adjust.", "(t)脱下、(d)丢弃，或 (=)调整槽位。"},
        {"(w)ear, (d)rop, or (=)adjust.", "(w)穿戴、(d)丢弃，或 (=)调整槽位。"},
        {"(w)ield, (d)rop, or (=)adjust.", "(w)装备、(d)丢弃，或 (=)调整槽位。"},
        {"(u)nwield, (d)rop, or (=)adjust.", "(u)卸下、(d)丢弃，或 (=)调整槽位。"},
        {"(q)uaff, (d)rop, or (=)adjust.", "(q)饮用、(d)丢弃，或 (=)调整槽位。"},
        {"(r)ead, (d)rop, or (=)adjust.", "(r)阅读、(d)丢弃，或 (=)调整槽位。"},
        {"(P)ut on, (d)rop, or (=)adjust.", "(P)佩戴、(d)丢弃，或 (=)调整槽位。"},
        {"(R)emove, (d)rop, or (=)adjust.", "(R)摘下、(d)丢弃，或 (=)调整槽位。"},
        {"(v)oke, (d)rop, or (=)adjust.", "(v)激发、(d)丢弃，或 (=)调整槽位。"},
        {"(f)ire, (Q)uiver, (d)rop, or (=)adjust.", "(f)发射、(Q)备箭、(d)丢弃，或 (=)调整槽位。"},
        {"(d)rop or (=)adjust.", "(d)丢弃或 (=)调整槽位。"},

        // Skills
        {"Fighting", "格斗"},
        {"Short Blades", "短刃"},
        {"Long Blades", "长刃"},
        {"Axes", "斧类"},
        {"Maces & Flails", "锤与连枷"},
        {"Polearms", "长柄武器"},
        {"Staves", "法杖"},
        {"Unarmed Combat", "徒手搏击"},
        {"Ranged Weapons", "远程武器"},
        {"Throwing", "投掷"},
        {"Dodging", "闪避"},
        {"Stealth", "潜行"},
        {"Shields", "盾牌"},
        {"Spellcasting", "施法"},
        {"Conjurations", "咒法学"},
        {"Hexes", "妖术学"},
        {"Summonings", "召唤学"},
        {"Necromancy", "死灵学"},
        {"Forgecraft", "锻造学"},
        {"Translocations", "传送学"},
        {"Alchemy", "炼金学"},
        {"Fire Magic", "火焰魔法"},
        {"Ice Magic", "寒冰魔法"},
        {"Air Magic", "气系魔法"},
        {"Earth Magic", "土系魔法"},
        {"Invocations", "祈祷神力"},
        {"Evocations", "魔具激发"},
        {"Shapeshifting", "变形学"},

        // Standalone weapon / item names (critical for split FSOP_TEXT segments!)
        {"rapier", "细剑"},
        {"flail", "连枷"},
        {"war axe", "战斧"},
        {"hand axe", "手斧"},
        {"broad axe", "宽斧"},
        {"battleaxe", "大战斧"},
        {"executioner's axe", "处决巨斧"},
        {"trident", "三叉戟"},
        {"demon trident", "恶魔三叉戟"},
        {"spear", "长矛"},
        {"halberd", "长戟"},
        {"glaive", "关刀"},
        {"bardiche", "月斧长戟"},
        {"scythe", "长镰"},
        {"long sword", "长剑"},
        {"short sword", "短剑"},
        {"dagger", "匕首"},
        {"quick blade", "迅捷短刃"},
        {"scimitar", "弯刀"},
        {"falchion", "宽刃刀"},
        {"demon blade", "恶魔之刃"},
        {"double sword", "双刃剑"},
        {"triple sword", "三刃巨剑"},
        {"great sword", "巨剑"},
        {"greatsword", "巨剑"},
        {"mace", "钉头锤"},
        {"club", "木棒"},
        {"whip", "长鞭"},
        {"demon whip", "恶魔之鞭"},
        {"morningstar", "晨星锤"},
        {"eveningstar", "暮星锤"},
        {"dire flail", "重连枷"},
        {"great mace", "巨锤"},
        {"giant club", "巨人木棒"},
        {"giant spiked club", "巨人狼牙棒"},
        {"quarterstaff", "长棍"},
        {"lajatang", "双刃禅杖"},
        {"shortbow", "短弓"},
        {"longbow", "长弓"},
        {"orcbow", "兽人重弓"},
        {"arbalest", "重弩"},
        {"triple crossbow", "三连弩"},
        {"sling", "投石索"},
        {"hand cannon", "手炮"},
        {"fustibalus", "长柄投石索"},
        {"claws", "爪击"},
        {"unarmed", "徒手"},
    };
    return m;
}

static string _translate_species_job_tokens(string s)
{
    static const pair<const char *, const char *> tokens[] = {
        {"Mountain Dwarf", "山地矮人"},
        {"Vine Stalker", "藤蔓潜行者"},
        {"Deep Elf", "暗精灵"},
        {"Gale Centaur", "疾风半人马"},
        {"Cinder Acolyte", "灰烬侍僧"},
        {"Chaos Knight", "混沌骑士"},
        {"Hedge Wizard", "荒野巫师"},
        {"Fire Elementalist", "火元素师"},
        {"Ice Elementalist", "冰元素师"},
        {"Air Elementalist", "风元素师"},
        {"Earth Elementalist", "土元素师"},
        {"Minotaur", "牛头人"},
        {"Merfolk", "人鱼"},
        {"Gargoyle", "石像鬼"},
        {"Draconian", "龙裔"},
        {"Armataur", "铠甲半人马"},
        {"Poltergeist", "骚灵"},
        {"Spriggan", "树精"},
        {"Revenant", "亡灵骑士"},
        {"Formicid", "蚁人"},
        {"Octopode", "章鱼人"},
        {"Demonspawn", "魔裔"},
        {"Demigod", "半神"},
        {"Barachi", "蛙人"},
        {"Coglin", "齿轮地精"},
        {"Kobold", "狗头人"},
        {"Vampire", "吸血鬼"},
        {"Djinni", "灯神"},
        {"Human", "人类"},
        {"Troll", "巨魔"},
        {"Gnoll", "豺狼人"},
        {"Tengu", "天狗"},
        {"Mummy", "木乃伊"},
        {"Felid", "猫灵"},
        {"Djinn", "灯神"},
        {"Ghoul", "食尸鬼"},
        {"Naga", "娜迦"},
        {"Oni", "鬼族"},
        {"Shapeshifter", "变形者"},
        {"Necromancer", "死灵法师"},
        {"Forgewright", "锻造师"},
        {"Hexslinger", "诅咒射手"},
        {"Gladiator", "角斗士"},
        {"Berserker", "狂战士"},
        {"Artificer", "巧匠"},
        {"Enchanter", "附魔师"},
        {"Alchemist", "炼金术士"},
        {"Wanderer", "流浪者"},
        {"Conjurer", "咒术师"},
        {"Summoner", "召唤师"},
        {"Fighter", "战士"},
        {"Brigand", "强盗"},
        {"Hunter", "猎人"},
        {"Delver", "潜探者"},
        {"Warper", "空间术士"},
        {"Reaver", "掠夺者"},
        {"Monk", "武僧"},
    };
    for (const auto &kv : tokens)
        _replace_word(s, kv.first, kv.second);
    return s;
}

static string _translate_items_and_terms(string s)
{
    // Longer multi-word item/branch/god/monster terms first so shorter words don't split them
    static const pair<const char *, const char *> terms[] = {
        // Potions
        {"potion of heal wounds", "疗伤药水"},
        {"potions of heal wounds", "疗伤药水"},
        {"potion of curing", "治愈药水"},
        {"potions of curing", "治愈药水"},
        {"potion of might", "力量药水"},
        {"potions of might", "力量药水"},
        {"potion of haste", "加速药水"},
        {"potions of haste", "加速药水"},
        {"potion of berserk rage", "狂暴药水"},
        {"potion of brilliance", "睿智药水"},
        {"potion of resistance", "抗性药水"},
        {"potion of magic", "魔力药水"},
        {"potion of invisibility", "隐身药水"},
        {"potion of cancellation", "净化药水"},
        {"potion of lignification", "树化药水"},
        {"potion of enlightenment", "启迪药水"},
        {"potion of ambrosia", "琼浆药水"},
        {"potion of mutation", "突变药水"},
        {"potion of attraction", "吸引药水"},

        // Scrolls
        {"scroll of identify", "鉴定卷轴"},
        {"scrolls of identify", "鉴定卷轴"},
        {"scroll of teleportation", "传送卷轴"},
        {"scrolls of teleportation", "传送卷轴"},
        {"scroll of blinking", "瞬移卷轴"},
        {"scrolls of blinking", "瞬移卷轴"},
        {"scroll of fear", "恐惧卷轴"},
        {"scroll of fog", "迷雾卷轴"},
        {"scroll of silence", "沉默卷轴"},
        {"scroll of summoning", "召唤卷轴"},
        {"scroll of enchant weapon", "武器附魔卷轴"},
        {"scroll of enchant armour", "护甲附魔卷轴"},
        {"scroll of brand weapon", "武器烙印卷轴"},
        {"scroll of acquirement", "祈愿卷轴"},
        {"scroll of magic mapping", "魔法地图卷轴"},
        {"scroll of noise", "噪音卷轴"},
        {"scroll of immolation", "献祭卷轴"},
        {"scroll of torment", "折磨卷轴"},
        {"scroll of vulnerability", "脆弱卷轴"},
        {"scroll of poison", "剧毒卷轴"},
        {"scroll of holy word", "圣言卷轴"},
        {"scroll of butterflies", "幻蝶卷轴"},
        {"scroll of revelation", "洞察卷轴"},

        // Wands & Jewellery
        {"wand of flame", "火焰魔杖"},
        {"wand of iceblast", "冰爆魔杖"},
        {"wand of acid", "酸液魔杖"},
        {"wand of paralysis", "麻痹魔杖"},
        {"wand of polymorph", "变形魔杖"},
        {"wand of charming", "魅惑魔杖"},
        {"wand of digging", "挖掘魔杖"},
        {"wand of mindburst", "心灵冲击魔杖"},
        {"wand of roots", "缠绕魔杖"},
        {"wand of light", "圣光魔杖"},
        {"wand of quicksilver", "水银魔杖"},
        {"wand of warping", "扭曲魔杖"},
        {"ring of protection from fire", "抗火戒指"},
        {"ring of protection from cold", "抗冰戒指"},
        {"ring of poison resistance", "抗毒戒指"},
        {"ring of positive energy", "正能量戒指"},
        {"ring of willpower", "意志戒指"},
        {"ring of protection", "防护戒指"},
        {"ring of evasion", "闪避戒指"},
        {"ring of strength", "力量戒指"},
        {"ring of intelligence", "智力戒指"},
        {"ring of dexterity", "敏捷戒指"},
        {"ring of wizardry", "巫术戒指"},
        {"ring of stealth", "潜行戒指"},
        {"ring of flight", "飞行戒指"},
        {"ring of see invisible", "透视戒指"},
        {"ring of slaying", "杀戮戒指"},
        {"ring of ice", "寒冰戒指"},
        {"ring of fire", "火焰戒指"},
        {"ring of magical power", "魔力戒指"},
        {"amulet of guardian spirit", "守护灵护身符"},
        {"amulet of regeneration", "再生护身符"},
        {"amulet of magic regeneration", "魔力再生护身符"},
        {"amulet of reflection", "反射护身符"},
        {"amulet of faith", "信仰护身符"},
        {"amulet of acrobat", "杂技护身符"},
        {"amulet of chemistry", "炼金护身符"},
        {"amulet of dissipation", "消散护身符"},
        {"amulet of vitality", "活力护身符"},
        {"amulet of wild magic", "狂野魔法护身符"},
        {"amulet of inaccuracy", "失准护身符"},
        {"amulet of harm", "伤害护身符"},

        // Armour & Shields
        {"crystal plate armour", "水晶板甲"},
        {"golden dragon scales", "金龙鳞甲"},
        {"pearl dragon scales", "珍珠龙鳞甲"},
        {"fire dragon scales", "火龙鳞甲"},
        {"ice dragon scales", "冰龙鳞甲"},
        {"storm dragon scales", "风暴龙鳞甲"},
        {"shadow dragon scales", "暗影龙鳞甲"},
        {"acid dragon scales", "酸龙鳞甲"},
        {"steam dragon scales", "蒸汽龙鳞甲"},
        {"quicksilver dragon scales", "水银龙鳞甲"},
        {"swamp dragon scales", "沼泽龙鳞甲"},
        {"troll leather armour", "巨魔皮甲"},
        {"leather armour", "皮甲"},
        {"ring mail", "环甲"},
        {"scale mail", "鳞甲"},
        {"chain mail", "锁子甲"},
        {"plate armour", "板甲"},
        {"animal skin", "兽皮甲"},
        {"pair of boots", "靴子"},
        {"pair of gloves", "手套"},
        {"orb of light", "光明宝珠"},
        {"orb of guile", "诡诈宝珠"},
        {"orb of wrath", "狂怒宝珠"},
        {"orb of energy", "能量宝珠"},
        {"orb of mayhem", "混乱宝珠"},
        {"kite shield", "鸢盾"},
        {"tower shield", "塔盾"},
        {"buckler", "小圆盾"},
        {"helmet", "头盔"},
        {"cloak", "斗篷"},
        {"scarf", "围巾"},
        {"robe", "长袍"},
        {"hat", "帽子"},

        // Weapons
        {"executioner's axe", "处决巨斧"},
        {"giant spiked club", "巨人狼牙棒"},
        {"triple crossbow", "三连弩"},
        {"demon trident", "恶魔三叉戟"},
        {"demon blade", "恶魔之刃"},
        {"demon whip", "恶魔之鞭"},
        {"double sword", "双刃剑"},
        {"triple sword", "三刃巨剑"},
        {"great sword", "巨剑"},
        {"greatsword", "巨剑"},
        {"short sword", "短剑"},
        {"long sword", "长剑"},
        {"quick blade", "迅捷短刃"},
        {"hand cannon", "手炮"},
        {"giant club", "巨人木棒"},
        {"great mace", "巨锤"},
        {"dire flail", "重连枷"},
        {"quarterstaff", "长棍"},
        {"hand axe", "手斧"},
        {"war axe", "战斧"},
        {"broad axe", "宽斧"},
        {"battleaxe", "大战斧"},
        {"morningstar", "晨星锤"},
        {"eveningstar", "暮星锤"},
        {"shortbow", "短弓"},
        {"longbow", "长弓"},
        {"orcbow", "兽人重弓"},
        {"arbalest", "重弩"},
        {"fustibalus", "长柄投石索"},
        {"lajatang", "双刃禅杖"},
        {"scimitar", "弯刀"},
        {"falchion", "宽刃刀"},
        {"trident", "三叉戟"},
        {"halberd", "长戟"},
        {"bardiche", "月斧长戟"},
        {"glaive", "关刀"},
        {"rapier", "细剑"},
        {"dagger", "匕首"},
        {"spear", "长矛"},
        {"flail", "连枷"},
        {"mace", "钉头锤"},
        {"club", "木棒"},
        {"whip", "长鞭"},
        {"scythe", "长镰"},
        {"sling", "投石索"},
        {"throwing nets", "投网"},
        {"throwing net", "投网"},
        {"quill talisman", "尖刺护符"},
        {"protean talisman", "千变护符"},
        {"inkwell talisman", "墨瓶护符"},
        {"hive talisman", "蜂巢护符"},
        {"sanguine talisman", "猩红护符"},
        {"spore talisman", "孢子护符"},
        {"beast talisman", "野兽护符"},
        {"flux talisman", "混沌护符"},
        {"maw talisman", "巨口护符"},
        {"blade talisman", "利刃护符"},
        {"serpent talisman", "巨蛇护符"},
        {"granite talisman", "花岗岩护符"},
        {"death talisman", "死神护符"},
        {"storm talisman", "风暴护符"},
        {"dragon-coil talisman", "盘龙护符"},
        {"talisman", "护符"},
        {"boomerang", "回旋镖"},
        {"boomerangs", "回旋镖"},
        {"javelin", "标枪"},
        {"javelins", "标枪"},
        {"darts", "飞镖"},
        {"dart", "飞镖"},
        {"stones", "石子"},
        {"stone", "石子"},
        {"claws", "爪击"},
        {"unarmed", "徒手"},

        // Gods
        {"The Shining One", "光辉之主"},
        {"Nemelex Xobeh", "命运之神"},
        {"Kikubaaqudgha", "死灵之神"},
        {"Hepliaklqana", "祖先之神"},
        {"Yredelemnul", "冥界之神"},
        {"Cheibriados", "缓行之神"},
        {"Ashenzari", "灰烬之神"},
        {"Dithmenos", "暗影之神"},
        {"Elyvilon", "治愈女神"},
        {"Sif Muna", "魔法女神"},
        {"Wu Jian", "武剑议会"},
        {"Okawaru", "战神奥卡瓦鲁"},
        {"Vehumet", "毁灭法神"},
        {"Makhleb", "毁灭之神"},
        {"Uskayaw", "律动之神"},
        {"Qazlal", "风暴之神"},
        {"Lugonu", "扭曲之神"},
        {"Fedhas", "自然之神"},
        {"Gozag", "黄金之神"},
        {"Beogh", "贝奥格"},
        {"Ignis", "焰火之神"},
        {"Jiyva", "史莱姆之神"},
        {"Trog", "狂战之神"},
        {"Xom", "混沌之神"},
        {"Zin", "秩序之神"},

        // Common monsters
        {"frilled lizard", "褶伞蜥"},
        {"ball python", "球蟒"},
        {"orc warrior", "兽人战士"},
        {"orc priest", "兽人祭司"},
        {"orc wizard", "兽人巫师"},
        {"crimson imp", "绯红小恶魔"},
        {"white imp", "苍白小恶魔"},
        {"shadow imp", "暗影小恶魔"},
        {"hobgoblin", "大地精"},
        {"goblin", "哥布林"},
        {"quokka", "短尾矮袋鼠"},
        {"jackal", "豺狼"},
        {"adder", "毒蛇"},
        {"bullfrog", "牛蛙"},
        {"iguana", "鬣蜥"},
        {"scorpion", "蝎子"},
        {"centaur", "半人马"},
        {"skeleton", "骷髅"},
        {"zombie", "僵尸"},
        {"phantom", "幻影"},
        {"wight", "尸妖"},
        {"hound", "猎犬"},
        {"jelly", "史莱姆"},
        {"endoplasm", "内质软泥"},
        {"Endoplasm", "内质软泥"},
        {"dart slug", "飞镖蛞蝓"},
        {"leopard gecko", "豹纹守宫"},
        {"ribbon worm", "缎带蠕虫"},
        {"frilled lizard", "褶伞蜥"},
        {"ball python", "球蟒"},
        {"gnoll", "豺狼人"},
        {"kobold", "狗头人"},
        {"giant cockroach", "巨型蟑螂"},
        {"ooze", "软泥怪"},
        {"ogre", "食人魔"},
        {"hydra", "九头蛇"},
        {"wyvern", "双足飞龙"},
        {"dragon", "巨龙"},
        {"lich", "巫妖"},
        {"orc", "兽人"},
        {"rat", "老鼠"},
        {"bat", "蝙蝠"},
        {"worm", "蠕虫"},
        {"imp", "小恶魔"},
        {"yak", "牦牛"},

        // Common spells (parchments / library / cast messages)
        {"Magic Dart", "魔法飞弹"},
        {"Sandblast", "沙暴术"},
        {"Freeze", "冰冻术"},
        {"Shock", "电击术"},
        {"Sting", "毒刺术"},
        {"Flame Wave", "烈焰波"},
        {"Searing Ray", "灼热射线"},
        {"Conjure Flame", "召唤烈焰"},
        {"Blink", "瞬移术"},
        {"Passwall", "穿墙术"},
        {"Swiftness", "迅捷术"},
        {"Apportation", "隔空取物"},
        {"Slow", "迟缓术"},
        {"Confuse", "困惑术"},
        {"Ensorcelled Hibernation", "催眠术"},
        {"Animate Dead", "操控死尸"},
        {"Call Imp", "召唤小恶魔"},
        {"Call Canine Familiar", "召唤猎犬"},
        {"Beastly Appendage", "兽爪附体"},
        {"Stone Arrow", "岩石箭"},
        {"Throw Icicle", "投掷冰锥"},
        {"Lightning Bolt", "闪电箭"},
        {"Fireball", "火球术"},
        {"Mephitic Cloud", "毒雾术"},
        {"Olgreb's Toxic Radiance", "剧毒光环"},
        {"Ozocubu's Armour", "寒冰护甲"},
        {"Repel Missiles", "偏转投射"},

        // Unidentified items, parchments, gold & common descriptors
        {"gold pieces", "枚金币"},
        {"gold piece", "枚金币"},
        {"curare-tipped darts", "剧毒箭毒飞镖"},
        {"curare-tipped dart", "剧毒箭毒飞镖"},
        {"poisoned darts", "剧毒飞镖"},
        {"poisoned dart", "剧毒飞镖"},
        {"atropa-tipped darts", "致盲飞镖"},
        {"datura-tipped darts", "狂乱飞镖"},
        {"dispersal darts", "瞬移驱散飞镖"},
        {"open gate here.", "一扇敞开的大门。"},
        {"closed gate here.", "一扇关闭的大门。"},
        {"open door here.", "一扇敞开的门。"},
        {"closed door here.", "一扇关闭的门。"},
        {"open gate", "敞开的大门"},
        {"closed gate", "关闭的大门"},
        {"runed gate", "符文封印大门"},
        {"clear gate", "透明大门"},
        {"large rocks", "巨石"},
        {"large rock", "巨石"},
        {"parchment of", "法术羊皮纸·"},
        {"of fire resistance", "（抗火）"},
        {"of cold resistance", "（抗冰）"},
        {"of poison resistance", "（抗毒）"},
        {"of positive energy", "（抗负能）"},
        {"of willpower", "（意志）"},
        {"of reflection", "（反射）"},
        {"of see invisible", "（透视）"},
        {"of stealth", "（潜行）"},
        {"of flying", "（飞行）"},
        {"of protection", "（防护）"},
        {"of flaming", "（烈焰）"},
        {"of freezing", "（寒冰）"},
        {"of electrocution", "（雷电）"},
        {"of venom", "（剧毒）"},
        {"of vampirism", "（吸血）"},
        {"of draining", "（吸能）"},
        {"of heavy", "（重击）"},
        {"of speed", "（迅捷）"},
        {"of distortion", "（扭曲）"},
        {"of strength", "（力量）"},
        {"of intelligence", "（智力）"},
        {"of dexterity", "（敏捷）"},
        {"smoky", "烟雾状"},
        {"inky", "墨色"},
        {"bubbling", "冒泡"},
        {"glowing", "发光"},
        {"fizzy", "起泡"},
        {"viscous", "粘稠"},
        {"cloudy", "浑浊"},
        {"sparkling", "闪耀"},
        {"shimmering", "微光"},
        {"swirling", "旋涡"},
        {"luminous", "莹亮"},
        {"fuming", "冒烟"},
        {"syrupy", "糖浆状"},
        {"milky", "乳白"},
        {"oily", "油状"},
        {"icy", "冰晶"},
        {"clear", "透明"},
        {"murky", "暗浊"},
        {"metallic", "金属色"},
        {"ruby", "宝石红"},
        {"emerald", "翡翠绿"},
        {"sapphire", "宝石蓝"},
        {"amber", "琥珀色"},
        {"crimson", "绯红"},
        {"golden", "金色"},
        {"silvery", "银色"},
        {"cyan", "青色"},
        {"violet", "紫罗兰色"},
        {"purple", "紫色"},
        {"yellow", "黄色"},
        {"green", "绿色"},
        {"blue", "蓝色"},
        {"red", "红色"},
        {"white", "白色"},
        {"black", "黑色"},
        {"brown", "棕色"},
        {"orange", "橙色"},
        {"pink", "粉色"},
        {"grey", "灰色"},
        {"potions", "药水"},
        {"potion", "药水"},
        {"scrolls", "卷轴"},
        {"scroll", "卷轴"},
        {"rings", "戒指"},
        {"ring", "戒指"},
        {"amulets", "护身符"},
        {"amulet", "护身符"},
        {"wands", "魔杖"},
        {"wand", "魔杖"},

        // Branches
        {"Dungeon", "地牢"},
        {"Temple", "神庙"},
        {"Lair", "巢穴"},
        {"Vaults", "宝库"},
        {"Depths", "深渊层"},
        {"Abyss", "无尽深渊"},
        {"Crypt", "墓穴"},
        {"Tomb", "古墓"},
        {"Swamp", "泥沼"},
        {"Shoals", "浅滩"},
        {"Snake", "蛇穴"},
        {"Spider", "蜘蛛巢"},
        {"Slime", "史莱姆坑"},
        {"Elf", "精灵大厅"},
        {"Orc", "兽人矿坑"},
        {"Zot", "佐特领域"},
        {"Hell", "地狱"},
        {"Pan", "万魔殿"},
        {"Bazaar", "集市"},
        {"Sewer", "下水道"},
        {"Ossuary", "藏骨堂"},
        {"Bailey", "堡垒"},
        {"Volcano", "火山"},
        {"Gauntlet", "试炼场"},
    };
    for (const auto &kv : terms)
        _replace_word(s, kv.first, kv.second);

    // Strip redundant English indefinite article "a " / "an " immediately before translated CJK or "+N "
    size_t pos = 0;
    while ((pos = s.find("a +", pos)) != string::npos)
    {
        if (pos == 0 || !_is_ascii_word_char(s[pos - 1]))
            s.erase(pos, 2);
        else
            pos += 3;
    }
    pos = 0;
    while ((pos = s.find("an +", pos)) != string::npos)
    {
        if (pos == 0 || !_is_ascii_word_char(s[pos - 1]))
            s.erase(pos, 3);
        else
            pos += 4;
    }
    // Strip "a " / "an " right before a UTF-8 CJK byte (>= 0xE3)
    for (size_t i = 0; i + 1 < s.size(); ++i)
    {
        if (s[i] == 'a'
            && (i == 0 || !_is_ascii_word_char(s[i - 1]))
            && i + 2 < s.size() && s[i + 1] == ' '
            && static_cast<unsigned char>(s[i + 2]) >= 0xE3)
        {
            s.erase(i, 2);
            if (i > 0) --i;
        }
        else if (s[i] == 'a'
                 && i > 0 && static_cast<unsigned char>(s[i - 1]) >= 0x80
                 && static_cast<unsigned char>(s[i + 1]) >= 0xE3)
        {
            s.erase(i, 1);
            if (i > 0) --i;
        }
        else if (i + 3 < s.size() && s[i] == 'a' && s[i + 1] == 'n' && s[i + 2] == ' '
                 && (i == 0 || !_is_ascii_word_char(s[i - 1]))
                 && static_cast<unsigned char>(s[i + 3]) >= 0xE3)
        {
            s.erase(i, 3);
            if (i > 0) --i;
        }
    }
    return s;
}

static string _translate_line(const string &line)
{
    if (line.empty())
        return line;

    // 1. Exact lookup on full line
    const auto &exact = _exact_ui_map();
    auto it = exact.find(line);
    if (it != exact.end())
        return it->second;

    // Preserve leading/trailing spaces if trimmed core matches exactly
    size_t lead = 0;
    while (lead < line.size() && line[lead] == ' ')
        ++lead;
    size_t trail = line.size();
    while (trail > lead && line[trail - 1] == ' ')
        --trail;
    if (lead > 0 || trail < line.size())
    {
        string core = line.substr(lead, trail - lead);
        auto it2 = exact.find(core);
        if (it2 != exact.end())
            return line.substr(0, lead) + it2->second + line.substr(trail);
    }

    // Preserve menu hotkey prefix like " a - " / " a + " / "a - " / "Tab - "
    if (line.size() >= 5 && line[0] == ' '
        && ((line[1] >= 'a' && line[1] <= 'z') || (line[1] >= 'A' && line[1] <= 'Z'))
        && line[2] == ' ' && (line[3] == '-' || line[3] == '+' || line[3] == '#' || line[3] == '*')
        && line[4] == ' ')
    {
        string rest = line.substr(5);
        string tr_rest = _translate_line(rest);
        if (tr_rest != rest)
            return line.substr(0, 5) + tr_rest;
    }
    else if (line.size() >= 4
             && ((line[0] >= 'a' && line[0] <= 'z') || (line[0] >= 'A' && line[0] <= 'Z')
                 || (line[0] >= '0' && line[0] <= '9'))
             && line[1] == ' ' && line[2] == '-' && line[3] == ' ')
    {
        string rest = line.substr(4);
        string tr_rest = _translate_line(rest);
        if (tr_rest != rest)
            return line.substr(0, 4) + tr_rest;
    }

    // Handle "  Tab - <last combo or weapon>" / "Tab - <weapon>"
    {
        size_t tab_pos = line.find("Tab - ");
        if (tab_pos != string::npos && tab_pos <= 4)
        {
            string rest = line.substr(tab_pos + 6);
            string tr = _translate_items_and_terms(_translate_species_job_tokens(rest));
            if (tr != rest)
                return line.substr(0, tab_pos + 6) + tr;
        }
    }

    string out = line;

    // 2. Dynamic pattern templates
    if (_starts_with(out, "Hello, welcome to Dungeon Crawl Stone Soup "))
    {
        string rest = out.substr(strlen("Hello, welcome to Dungeon Crawl Stone Soup "));
        if (!rest.empty() && rest.back() == '!')
            rest.pop_back();
        return "你好，欢迎来到地牢爬行石汤 " + rest + "！";
    }
    if (_starts_with(out, "Play a game with a custom seed for version "))
    {
        string rest = out.substr(strlen("Play a game with a custom seed for version "));
        if (!rest.empty() && rest.back() == '.')
            rest.pop_back();
        return "使用自定义种子开始游戏（版本 " + rest + "）。";
    }
    if (_starts_with(out, "Custom seed: "))
        return "自定义种子：" + out.substr(strlen("Custom seed: "));

    if (_starts_with(out, "Welcome, ") && _ends_with(out, "."))
    {
        string name = out.substr(strlen("Welcome, "), out.size() - strlen("Welcome, ") - 1);
        _replace_all(name, "unnamed ", "未命名 ");
        size_t the_p = name.find(" the ");
        if (the_p != string::npos)
        {
            string head = name.substr(0, the_p);
            string tail = _translate_species_job_tokens(name.substr(the_p + 5));
            tail = zh_translate_player_title(tail);
            return "欢迎，" + head + " · " + tail + "。";
        }
        return "欢迎，" + _translate_species_job_tokens(name) + "。";
    }
    if (_starts_with(out, "Welcome back, "))
    {
        string rest = out.substr(strlen("Welcome back, "));
        bool had_dot = (!rest.empty() && rest.back() == '.');
        if (had_dot) rest.pop_back();
        size_t the_p = rest.find(" the ");
        if (the_p != string::npos)
        {
            string head = rest.substr(0, the_p);
            string tail = _translate_species_job_tokens(rest.substr(the_p + 5));
            tail = zh_translate_player_title(tail);
            return "欢迎回来，" + head + " · " + tail + (had_dot ? "。" : "");
        }
        return "欢迎回来，" + _translate_species_job_tokens(rest) + (had_dot ? "。" : "");
    }

    if (_starts_with(out, "You are a ") || _starts_with(out, "You are an "))
    {
        const size_t p = _starts_with(out, "You are an ") ? 11 : 10;
        string rest = out.substr(p);
        if (!rest.empty() && rest.back() == '.')
            rest.pop_back();
        return "你是一名" + _translate_species_job_tokens(rest) + "。";
    }

    if (_starts_with(out, "It can be maximally enchanted to "))
    {
        string rest = out.substr(strlen("It can be maximally enchanted to "));
        if (!rest.empty() && rest.back() == '.')
            rest.pop_back();
        return "最高可附魔至 " + rest + "。";
    }

    // Hints mode character choice lines (e.g. "Mountain Dwarf Berserker (Melee oriented ...)")
    if (out.find("(Melee oriented character with divine support)") != string::npos
        || out.find("(Magic oriented character)") != string::npos
        || out.find("(Ranged fighter)") != string::npos)
    {
        _replace_all(out, "(Melee oriented character with divine support)", "（带神明助力的近战角色）");
        _replace_all(out, "(Magic oriented character)", "（魔法输出型角色）");
        _replace_all(out, "(Ranged fighter)", "（远程射手型角色）");
        out = _translate_species_job_tokens(out);
        return out;
    }

    // Inline phrase replacements for structured descriptions, menus, and status info
    if (out.find("gear slots") != string::npos || out.find("consumable slots") != string::npos)
    {
        _replace_all(out, "Gear: ", "装备：");
        _replace_all(out, "gear slots", "装备格");
        _replace_all(out, "Consumables: ", "消耗品：");
        _replace_all(out, "consumable slots", "消耗品格");
        _replace_all(out, "(Left/Right/Tab to switch category)", "（左右键 / Tab 切换分类）");
    }
    if (out.find("go to first with") != string::npos || out.find("select all with") != string::npos)
    {
        _replace_all(out, "(go to first with ", "（快捷键 ");
        _replace_all(out, "(select all with ", "（全选快捷键 ");
        _replace_all(out, ")", "）");
        _replace_all(out, "Hand Weapons", "手持武器");
        _replace_all(out, "Armour", "护甲");
        _replace_all(out, "Weapons", "武器");
        _replace_all(out, "Jewellery", "饰品");
        _replace_all(out, "Potions", "药水");
        _replace_all(out, "Scrolls", "卷轴");
        _replace_all(out, "Wands", "魔杖");
        _replace_all(out, "Evocables", "可激发物品");
        _replace_all(out, "Missiles", "投射物");
        _replace_all(out, "Talismans", "护符");
    }

    // Skill menu footer & hints
    _replace_all(out, "The relative cost of raising each skill is in <cyan>cyan</cyan>.",
                 "提升各项技能的相对开销以<cyan>青色</cyan>显示。");
    _replace_all(out, "The relative cost of raising each skill is in ",
                 "提升各项技能的相对开销以");
    _replace_all(out, "The species aptitude is in <white>white</white>.",
                 "种族技能资质以<white>白色</white>显示。");
    _replace_all(out, "The species aptitude is in ",
                 "种族技能资质以");
    _replace_all(out, "The current training targets, if any.",
                 "当前设定的技能训练目标（如有）。");
    _replace_all(out, "The percentage of the progress done before reaching next level is in <cyan>cyan</cyan>.",
                 "距离下一级已完成的进度百分比以<cyan>青色</cyan>显示。");
    _replace_all(out, "Bonus from skill manuals is in <lightred>red</lightred>.",
                 "技能手册带来的加成以<lightred>红色</lightred>显示。");
    _replace_all(out, "<cyan>cyan</cyan>", "<cyan>青色</cyan>");
    _replace_all(out, "<white>white</white>", "<white>白色</white>");
    _replace_all(out, "<lightred>red</lightred>", "<lightred>红色</lightred>");
    _replace_all(out, "[<yellow>?</yellow>] Skill descriptions", "[<yellow>?</yellow>] 技能说明");
    _replace_all(out, "[<yellow>?</yellow>] Help", "[<yellow>?</yellow>] 帮助");
    _replace_all(out, "[?] Help", "[?] 帮助");
    _replace_all(out, "<white>training</white>", "<white>修炼</white>");
    _replace_all(out, "<white>cost</white>", "<white>开销</white>");
    _replace_all(out, "<white>target</white>", "<white>目标</white>");
    _replace_all(out, "<white>progress</white>", "<white>进度</white>");
    _replace_all(out, "<white>auto</white>", "<white>自动</white>");
    _replace_all(out, "<white>manual</white>", "<white>手动</white>");
    _replace_all(out, ">training<", ">修炼<");
    _replace_all(out, ">cost<", ">开销<");
    _replace_all(out, ">target<", ">目标<");
    _replace_all(out, ">progress<", ">进度<");
    _replace_all(out, ">auto<", ">自动<");
    _replace_all(out, ">manual<", ">手动<");
    _replace_all(out, "training|", "修炼|");
    _replace_all(out, "|training", "|修炼");
    _replace_all(out, "cost|", "开销|");
    _replace_all(out, "|cost", "|开销");
    _replace_all(out, "target|", "目标|");
    _replace_all(out, "|target", "|目标");
    _replace_all(out, "progress|", "进度|");
    _replace_all(out, "|progress", "|进度");
    _replace_all(out, "training|cost", "修炼|开销");
    _replace_all(out, "cost|training", "开销|修炼");
    _replace_all(out, "target|cost", "目标|开销");
    _replace_all(out, "target|training", "目标|修炼");
    _replace_all(out, "progress|cost", "进度|开销");
    _replace_all(out, "Recognised items. (Select to toggle autopickup)", "已识别物品（选择可切换自动拾取）");
    _replace_all(out, "Unrecognised items.", "未识别物品。");
    _replace_all(out, "Magical Staves", "魔法法杖");
    _replace_all(out, "Magical ", "魔法");
    _replace_all(out, "Miscellaneous", "奇物杂项");
    _replace_all(out, "unknown magical staves", "未知魔法法杖");
    _replace_all(out, "unknown ", "未知");
    _replace_all(out, " (rare)", "（稀有）");
    _replace_all(out, " (Ench)", "（附魔）");
    _replace_all(out, "boxes of beasts", "唤兽魔盒");
    _replace_all(out, "box of beasts", "唤兽魔盒");
    _replace_all(out, "Gell's gravitambourines", "盖尔引力手鼓");
    _replace_all(out, "Gell's gravitambourine", "盖尔引力手鼓");
    _replace_all(out, "sacks of spiders", "蜘蛛魔袋");
    _replace_all(out, "sack of spiders", "蜘蛛魔袋");
    _replace_all(out, "condenser vanes", "凝气风向标");
    _replace_all(out, "condenser vane", "凝气风向标");
    _replace_all(out, "lightning rods", "引雷魔杖");
    _replace_all(out, "lightning rod", "引雷魔杖");
    _replace_all(out, "phials of floods", "洪水净瓶");
    _replace_all(out, "phial of floods", "洪水净瓶");
    _replace_all(out, "phantom mirrors", "幻影魔镜");
    _replace_all(out, "phantom mirror", "幻影魔镜");
    _replace_all(out, "tins of tremorstones", "震石铁罐");
    _replace_all(out, "tin of tremorstones", "震石铁罐");
    _replace_all(out, "figurines of a ziggurat", "通天塔雕像");
    _replace_all(out, "figurine of a ziggurat", "通天塔雕像");
    _replace_all(out, "potions of invisibility", "隐身药水");
    _replace_all(out, "potion of invisibility", "隐身药水");
    _replace_all(out, " of invisibility", "（隐身）");

    // Common menu footer navigation bars
    if (out.find("Letters toggle") != string::npos || out.find("toggle selected") != string::npos
        || out.find(" page down") != string::npos || out.find(" page up") != string::npos
        || out.find(" select") != string::npos || out.find(" exit") != string::npos
        || out.find(" accept (") != string::npos || out == "Up|Down" || out == ".|Space")
    {
        _replace_all(out, "Up|Down", "上下键");
        _replace_all(out, ".|Space", ".|空格");
        _replace_all(out, "Letters toggle", "字母键 切换选中");
        _replace_all(out, " toggle selected", " 切换当前项");
        _replace_all(out, " page down", " 下翻页");
        _replace_all(out, " page up", " 上翻页");
        _replace_all(out, " select", " 选择");
        _replace_all(out, " exit", " 返回");
        _replace_all(out, " accept (", " 确认（");
        _replace_all(out, " chosen)", " 项已选）");
    }

    // Unidentified scroll prefix
    _replace_all(out, "a scroll labelled ", "一卷未知卷轴 ");
    _replace_all(out, "scrolls labelled ", "卷未知卷轴 ");

    // Weapon aptitude suffix (works whether standalone segment or full line)
    _replace_all(out, " apt)", " 资质)");

    // Weapon & armour detailed description lines
    _replace_all(out, "This weapon's minimum attack delay (", "该武器的最小攻击延迟（");
    _replace_all(out, ") is reached at skill level ", "）需对应技能达到 ");
    _replace_all(out, "; use ", "；按 ");
    if (out.find(" to set ") != string::npos && out.find(" as a target for ") != string::npos)
    {
        _replace_all(out, " to set ", " 可将 ");
        _replace_all(out, " as a target for ", " 设为目标技能（");
        if (!out.empty() && out.back() == '.')
        {
            out.pop_back();
            out += "）。";
        }
    }
    _replace_all(out, "At current training (", "按当前修炼比例（");
    _replace_all(out, ") you reach ", "），达到 ");
    _replace_all(out, ") you would reach ", "），预计达到 ");
    _replace_all(out, "At 100% training ", "按 100% 全力修炼，");
    _replace_all(out, "At a training level of ", "按修炼比例 ");
    _replace_all(out, "you would reach ", "预计达到 ");
    _replace_all(out, "you reach ", "达到 ");
    _replace_all(out, " in the equivalent of ", " 级约相当于升级 ");
    _replace_all(out, " in about ", " 级约需升级 ");
    _replace_all(out, " XLs.", " 次。");
    // Dynamic item action bar (any combination from describe.cc:_actions_desc)
    if (out.find("(d)rop") != string::npos || out.find("(=)adjust") != string::npos
        || out.find("(i)nscribe") != string::npos || out.find("(s)kill target") != string::npos)
    {
        _replace_all(out, "(u)nwield", "(u)卸下");
        _replace_all(out, "(w)ield", "(w)装备");
        _replace_all(out, "(q)uiver", "(q)备箭");
        _replace_all(out, "qui(v)er", "(v)备箭");
        _replace_all(out, "(w)ear", "(w)穿戴");
        _replace_all(out, "(t)ake off", "(t)脱下");
        _replace_all(out, "e(v)oke", "(v)激发");
        _replace_all(out, "(r)ead", "(r)阅读");
        _replace_all(out, "(p)ut on", "(p)佩戴");
        _replace_all(out, "(P)ut on", "(P)佩戴");
        _replace_all(out, "(r)emove", "(r)摘下");
        _replace_all(out, "(R)emove", "(R)摘下");
        _replace_all(out, "(q)uaff", "(q)饮用");
        _replace_all(out, "(g)et", "(g)拾取");
        _replace_all(out, "(d)rop", "(d)丢弃");
        _replace_all(out, "(i)nscribe", "(i)铭刻");
        _replace_all(out, "(=)adjust", "(=)调整槽位");
        _replace_all(out, "(s)kill target", "(s)技能目标");
        _replace_all(out, "(g)o to location", "(g)前往位置");
        _replace_all(out, ", or ", "，或 ");
        _replace_all(out, ", ", "、");
        if (!out.empty() && out.back() == '.')
        {
            out.pop_back();
            out += "。";
        }
    }
    _replace_all(out, "Your skill: ", "当前技能等级：");
    _replace_all(out, "Current attack delay: ", "当前攻击延迟：");
    _replace_all(out, "Damage rating: ", "综合伤害评级：");
    _replace_all(out, "(Base ", "（基础 ");
    _replace_all(out, "(Dex)", "（敏捷）");
    _replace_all(out, "(Str)", "（力量）");
    _replace_all(out, "(Skill)", "（技能）");
    _replace_all(out, "This weapon falls into the '", "该武器属于「");
    _replace_all(out, "' category.", "」类别。");
    _replace_all(out, "It is extremely good for stabbing helpless or unaware enemies.", "极其擅长背刺无防备或被控制的敌人。");
    _replace_all(out, "It is very good for stabbing helpless or unaware enemies.", "非常擅长背刺无防备或被控制的敌人。");
    _replace_all(out, "It is good for stabbing helpless or unaware enemies.", "擅长背刺无防备或被控制的敌人。");
    _replace_all(out, "It is a one-handed weapon.", "这是一把单手武器。");
    _replace_all(out, "It is a two-handed weapon.", "这是一把双手武器。");
    _replace_all(out, "It can be used to cleave multiple enemies.", "攻击时可顺劈周围多个敌人。");
    _replace_all(out, "It can be used to reach across a tile.", "可隔一格进行突刺攻击。");
    _replace_all(out, "Base armour rating:", "基础护甲值：");
    _replace_all(out, "Encumbrance rating:", "负重值：");
    _replace_all(out, "Base damage:", "基础伤害：");
    _replace_all(out, "Base accuracy:", "基础命中：");
    _replace_all(out, "Base attack delay:", "基础攻击延迟：");
    _replace_all(out, "Minimum delay:", "最小攻击延迟：");
    _replace_all(out, "Your AC would decrease by ", "你的护甲值（AC）将降低 ");
    _replace_all(out, "Your AC would increase by ", "你的护甲值（AC）将提高 ");
    _replace_all(out, "Your EV would decrease by ", "你的闪避值（EV）将降低 ");
    _replace_all(out, "Your EV would increase by ", "你的闪避值（EV）将提高 ");
    _replace_all(out, "Your SH would decrease by ", "你的格挡值（SH）将降低 ");
    _replace_all(out, "Your SH would increase by ", "你的格挡值（SH）将提高 ");
    _replace_all(out, "Stash search prefixes:", "储藏搜索前缀：");
    _replace_all(out, "Menu/colouring prefixes:", "菜单/着色前缀：");
    if (out.find(", a level ") != string::npos)
    {
        size_t pos = out.find(", a level ");
        string name_part = out.substr(0, pos);
        string rest = out.substr(pos + strlen(", a level "));
        size_t sp = rest.find(' ');
        if (sp != string::npos)
        {
            string lv = rest.substr(0, sp);
            string sj = _translate_species_job_tokens(rest.substr(sp + 1));
            _replace_all(sj, ", worshipper of ", "，信仰");
            _replace_all(sj, " in ", " · 位于");
            out = name_part + "，" + lv + " 级 " + zh_translate_entity_phrase(sj);
        }
    }
    if (out.find("quick-load last game:") != string::npos
        || out.find("quick-start last combo:") != string::npos)
    {
        _replace_all(out, "quick-load last game:", "快速载入上次存档：");
        _replace_all(out, "quick-start last combo:", "快速开始上次组合：");
        _replace_all(out, " the ", " · ");
        out = _translate_species_job_tokens(out);
    }
    _replace_all(out, " (worn)", "（已穿戴）");
    _replace_all(out, " (in hand)", "（手持）");
    _replace_all(out, " (weapon)", "（武器）");
    _replace_all(out, " (quivered)", "（已备箭）");
    _replace_all(out, " (left hand)", "（左手）");
    _replace_all(out, " (right hand)", "（右手）");
    _replace_all(out, " (around neck)", "（已佩戴）");
    _replace_all(out, "Drop what?", "丢弃哪件物品？");
    _replace_all(out, "Wield which item?", "装备哪件武器？");
    _replace_all(out, "Wear which item?", "穿戴哪件护甲？");
    _replace_all(out, "Take off which item?", "脱下哪件护甲？");
    _replace_all(out, "Drink which item?", "饮用哪瓶药水？");
    _replace_all(out, "Read which item?", "阅读哪张卷轴？");
    _replace_all(out, "Put on which piece of jewellery?", "佩戴哪件饰品？");
    _replace_all(out, "Remove which piece of jewellery?", "摘下哪件饰品？");
    _replace_all(out, "Evoke which item?", "激发哪件物品？");
    _replace_all(out, "Quiver which item?", "将哪件物品设为备箭？");
    _replace_all(out, "Cast which spell?", "施放哪个法术？");
    _replace_all(out, "Memorise which spell?", "记忆哪个法术？");
    _replace_all(out, "Use which ability?", "使用哪项能力？");
    _replace_all(out, "(_ for help)", "（按 _ 查看帮助）");
    _replace_all(out, "(? for help)", "（按 ? 查看帮助）");
    _replace_all(out, "Press [p] or [ctrl-v] to paste a seed from the clipboard",
                 "按 [p] 或 [ctrl-v] 从剪贴板粘贴种子");
    _replace_all(out, "(overwriting the current value).", "（将覆盖当前值）。");
    _replace_all(out, "The seed will determine the dungeon layout, monsters, and items",
                 "种子决定了你在当前版本中探索到的地牢布局、怪物与物品，");
    _replace_all(out, "that you discover, relative to this version of crawl. Upgrading",
                 "结果与当前游戏版本绑定。中途升级游戏版本可能会影响");
    _replace_all(out, "mid-game may affect seeding. (See the manual for more details.)",
                 "种子生成结果。（详见游戏手册。）");

    // Skills & category names
    _replace_word(out, "Short Blades", "短刃");
    _replace_word(out, "Long Blades", "长刃");
    _replace_word(out, "Maces & Flails", "锤与连枷");
    _replace_word(out, "Unarmed Combat", "徒手搏击");
    _replace_word(out, "Ranged Weapons", "远程武器");
    _replace_word(out, "Fire Magic", "火焰魔法");
    _replace_word(out, "Ice Magic", "寒冰魔法");
    _replace_word(out, "Air Magic", "气系魔法");
    _replace_word(out, "Earth Magic", "土系魔法");
    _replace_word(out, "Polearms", "长柄武器");
    _replace_word(out, "Conjurations", "咒法学");
    _replace_word(out, "Summonings", "召唤学");
    _replace_word(out, "Necromancy", "死灵学");
    _replace_word(out, "Forgecraft", "锻造学");
    _replace_word(out, "Translocations", "传送学");
    _replace_word(out, "Invocations", "祈祷神力");
    _replace_word(out, "Evocations", "魔具激发");
    _replace_word(out, "Shapeshifting", "变形学");
    _replace_word(out, "Spellcasting", "施法");
    _replace_word(out, "Fighting", "格斗");
    _replace_word(out, "Throwing", "投掷");
    _replace_word(out, "Dodging", "闪避");
    _replace_word(out, "Stealth", "潜行");
    _replace_word(out, "Shields", "盾牌");
    _replace_word(out, "Armour", "护甲");
    _replace_word(out, "Alchemy", "炼金学");
    _replace_word(out, "Hexes", "妖术学");
    _replace_word(out, "Staves", "法杖");
    _replace_word(out, "Axes", "斧类");

    // Strip menu hotkey prefix like " a - " or "a + " so body can hit external exact/pattern dicts
    {
        size_t i = 0;
        while (i < out.size() && out[i] == ' ') ++i;
        if (i + 4 < out.size()
            && ((out[i] >= 'a' && out[i] <= 'z') || (out[i] >= 'A' && out[i] <= 'Z'))
            && out[i + 1] == ' ' && (out[i + 2] == '-' || out[i + 2] == '+' || out[i + 2] == '#')
            && out[i + 3] == ' ')
        {
            string pfx = out.substr(0, i + 4);
            string body = out.substr(i + 4);
            string hit;
            if (zh_ext_lookup_exact(body, hit) || zh_ext_match_pattern(body, hit))
                return pfx + hit;
        }
    }

    if (_starts_with(out, "Options read from "))
        return "已加载配置文件：" + out.substr(18);

    // Avoid touching copyright/attribution lines or stash prefix technical tags
    if (out.find("Copyright") == string::npos && out.find("{inventory}") == string::npos
        && out.find("identified ") == string::npos)
    {
        string ext_hit;
        if (zh_ext_lookup_exact(out, ext_hit))
            return ext_hit;
        if (zh_ext_match_pattern(out, ext_hit))
            return ext_hit;
        out = _translate_items_and_terms(out);
        if (_has_translatable_ascii(out))
            out = zh_ext_replace_entities_in_line(out);
    }

    return out;
}

} // namespace

string zh_translate_text(const string &text)
{
    if (!zh_ui_active() || text.empty())
        return text;

    const auto &exact = _exact_ui_map();
    auto it = exact.find(text);
    if (it != exact.end())
        return it->second;

    string ext_hit;
    if (zh_ext_lookup_exact(text, ext_hit))
        return ext_hit;
    // Let dedicated _translate_line rules handle "You are a/an <species> <job>." cleanly
    // before external generic "You are %s." -> "你处于%s状态" patterns match it!
    if (text.find('\n') == string::npos
        && !_starts_with(text, "You are a ")
        && !_starts_with(text, "You are an ")
        && zh_ext_match_pattern(text, ext_hit))
    {
        return ext_hit;
    }

    if (text.find('\n') == string::npos)
        return _translate_line(text);

    string result;
    result.reserve(text.size() + 32);
    size_t start = 0;
    while (start <= text.size())
    {
        size_t nl = text.find('\n', start);
        if (nl == string::npos)
        {
            result += _translate_line(text.substr(start));
            break;
        }
        result += _translate_line(text.substr(start, nl - start));
        result.push_back('\n');
        start = nl + 1;
        if (start == text.size())
            break;
    }
    return result;
}

static bool _is_ui_keyhelp_banner(const string &plain)
{
    static const char *const kMarkers[] = {
        " select", " exit", " page down", " page up", "Letters toggle",
        "toggle selected", "describe selected", "recognised", "unrecognised",
        "inventory", "all spells", "all abilities", "focus mode",
        "equip|unequip", "buy|examine", "acquire|examine", "assemble|examine",
        "shopping list", "buy marked", "mark item", "sort (",
        "Description|Quote", "Overview|Powers", "Skill descriptions",
        " chosen)", " accept (", "Keycode help", "Raw input:", "Input a key",
        "to abort", "to accept", "to clear selected", "Up|Down", ".|Space",
        "PgDn", "PgUp", "for menu,", "to cancel", "to quit",
        "training|", "|cost", "cost|", "|training", "target|", "|target", "progress|", "auto|", "|manual",
        "[!]:", "[?]", "[Tab]", "[tab]", "[Enter]", "[enter]", "[Esc]", "[esc]",
    };
    for (const char *m : kMarkers)
        if (plain.find(m) != string::npos)
            return true;
    return false;
}

static string _translate_keyhelp_fragment(const string &frag)
{
    // Exact single-token highlighted keys & tab labels inside <w>...</w>
    if (frag == "Up") return "上";
    if (frag == "Down") return "下";
    if (frag == "Space") return "空格";
    if (frag == "Enter" || frag == "enter") return "回车";
    if (frag == "PgDn") return "下页";
    if (frag == "PgUp") return "上页";
    if (frag == "bksp") return "退格";
    if (frag == "top") return "顶部";
    if (frag == "bot") return "底部";
    if (frag == "Overview") return "总览";
    if (frag == "Powers") return "神力";
    if (frag == "Wrath") return "神怒";
    if (frag == "Extra") return "附加";
    if (frag == "Description") return "详情";
    if (frag == "Quote") return "引言";
    if (frag == "equip") return "装备";
    if (frag == "unequip") return "卸下";
    if (frag == "buy") return "购买";
    if (frag == "examine") return "查看";
    if (frag == "acquire") return "获取";
    if (frag == "assemble") return "组装";
    if (frag == "off") return "关";
    if (frag == "on") return "开";
    if (frag == "wield") return "装备武器";
    if (frag == "wear") return "穿戴护甲";
    if (frag == "put on") return "佩戴饰品";
    if (frag == "remove") return "摘下";
    if (frag == "take off") return "脱下";
    if (frag == "quaff") return "饮用";
    if (frag == "read") return "阅读";
    if (frag == "evoke") return "激发";
    if (frag == "quiver") return "备箭";
    if (frag == "drop") return "丢弃";
    if (frag == "inscribe") return "铭刻";
    if (frag == "adjust") return "调整槽位";
    if (frag == "Help") return "帮助";
    if (frag == "Skill descriptions") return "技能说明";
    if (frag == "training") return "修炼";
    if (frag == "cost") return "开销";
    if (frag == "target") return "目标";
    if (frag == "progress") return "进度";
    if (frag == "auto") return "自动";
    if (frag == "manual") return "手动";

    string s = frag;
    _replace_all(s, "Letters toggle autopickup", "字母键 切换自动拾取");
    _replace_all(s, "Letters toggle", "字母键 切换选中");
    _replace_all(s, " toggle selected", " 切换当前项");
    _replace_all(s, " describe selected", " 查看所选");
    _replace_all(s, " unrecognised", " 未识别");
    _replace_all(s, " recognised", " 已识别");
    _replace_all(s, " page down", " 下翻页");
    _replace_all(s, " page up", " 上翻页");
    _replace_all(s, " accept (", " 确认（已选 ");
    _replace_all(s, " chosen)", " 项）");
    _replace_all(s, " inventory", " 背包物品");
    _replace_all(s, " all spells", " 全部法术");
    _replace_all(s, " all abilities", " 全部能力");
    _replace_all(s, " focus mode: ", " 专注模式：");
    _replace_all(s, " put item on shopping list", " 加入购物清单");
    _replace_all(s, " buy shopping list", " 购买清单商品");
    _replace_all(s, " buy marked items", " 购买所选商品");
    _replace_all(s, " mark item for purchase", " 标记待购商品");
    _replace_all(s, " select item for acquirement", " 选择获取物品");
    _replace_all(s, " select gizmo to assemble", " 选择组装装置");
    _replace_all(s, " examine items", " 查看物品");
    _replace_all(s, " examine item", " 查看物品");
    _replace_all(s, " examine gizmo", " 查看装置");
    _replace_all(s, " describe", " 查看详情");
    _replace_all(s, " sort (type)", " 排序（类型）");
    _replace_all(s, " sort (price)", " 排序（价格）");
    _replace_all(s, " sort (name)", " 排序（名称）");
    _replace_all(s, " sort (default)", " 排序（默认）");
    _replace_all(s, " sort (", " 排序（");
    _replace_all(s, " select", " 选择");
    _replace_all(s, " exit", " 返回");
    _replace_all(s, " to select", " 选择");
    _replace_all(s, " to clear selected", " 清除所选");
    _replace_all(s, " to abort", " 取消");
    _replace_all(s, " to accept", " 确认");
    _replace_all(s, "Raw input:", "原始输入：");
    _replace_all(s, "Keycode help.", "键码帮助。");
    _replace_all(s, "Skill descriptions", "技能说明");
    _replace_all(s, "Arrows/", "方向键/");
    _replace_all(s, "|Powers|Wrath|Extra", "|神力|神怒|附加");
    _replace_all(s, "|Powers|Wrath", "|神力|神怒");
    _replace_all(s, "|Wrath|Extra", "|神怒|附加");
    _replace_all(s, "Overview|Powers|", "总览|神力|");
    _replace_all(s, "Overview|Powers|Wrath|", "总览|神力|神怒|");
    _replace_all(s, "Overview|", "总览|");
    _replace_all(s, "|Powers|", "|神力|");
    _replace_all(s, "|Wrath", "|神怒");
    _replace_all(s, "|Extra", "|附加");
    _replace_all(s, "|Quote", "|引言");
    _replace_all(s, "Description|", "详情|");
    _replace_all(s, "|unequip", "|卸下");
    _replace_all(s, "equip|", "装备|");
    _replace_all(s, "buy|", "购买|");
    _replace_all(s, "|examine", "|查看");
    _replace_all(s, "acquire|", "获取|");
    _replace_all(s, "assemble|", "组装|");
    _replace_all(s, "off|", "关|");
    _replace_all(s, "|on", "|开");
    _replace_all(s, "|wield", "|装备武器");
    _replace_all(s, "wield|", "装备武器|");
    _replace_all(s, "|wear", "|穿戴护甲");
    _replace_all(s, "wear|", "穿戴护甲|");
    _replace_all(s, "|quaff", "|饮用");
    _replace_all(s, "quaff|", "饮用|");
    _replace_all(s, "|read", "|阅读");
    _replace_all(s, "read|", "阅读|");
    _replace_all(s, "|evoke", "|激发");
    _replace_all(s, "evoke|", "激发|");
    _replace_all(s, "|quiver", "|备箭");
    _replace_all(s, "quiver|", "备箭|");
    _replace_all(s, "|drop", "|丢弃");
    _replace_all(s, "drop|", "丢弃|");
    _replace_all(s, "training|", "修炼|");
    _replace_all(s, "|training", "|修炼");
    _replace_all(s, "cost|", "开销|");
    _replace_all(s, "|cost", "|开销");
    _replace_all(s, "target|", "目标|");
    _replace_all(s, "|target", "|目标");
    _replace_all(s, "progress|", "进度|");
    _replace_all(s, "|progress", "|进度");
    _replace_all(s, "auto|", "自动|");
    _replace_all(s, "|manual", "|手动");
    _replace_all(s, " for menu, ", " 打开菜单，");
    _replace_all(s, " to quit)", " 退出）");
    _replace_all(s, " to cancel)", " 取消）");
    return s;
}

static bool _zh_tags_balanced(const string &s)
{
    int depth = 0;
    for (size_t i = 0; i < s.size(); ++i)
    {
        if (s[i] == '<')
        {
            if (i + 1 < s.size() && s[i + 1] == '<')
            {
                ++i;
                continue;
            }
            size_t close = s.find('>', i + 1);
            if (close == string::npos)
                return false;
            if (i + 1 < s.size() && s[i + 1] == '/')
                --depth;
            else
                ++depth;
            if (depth < 0)
                return false;
            i = close;
        }
    }
    return depth == 0;
}

formatted_string zh_translate_formatted(const formatted_string &fs)
{
    if (!zh_ui_active() || fs.ops.empty())
        return fs;

    const string plain = fs.tostring();
    const bool is_keyhelp = _is_ui_keyhelp_banner(plain);

    // Whole-sentence colour-tag-preserving pass FIRST!
    // When colour tags split an English sentence like "You <lightred>critically</lightred> hit..."
    // or "Press <w>?</w> for help.", per-op translation turns it into mixed Chinese+English.
    if (!is_keyhelp && fs.ops.size() > 1 && plain.find('\n') == string::npos
        && _has_translatable_ascii(plain))
    {
        const string markup = fs.to_colour_string();
        string full_tr;
        if (zh_ext_lookup_exact(markup, full_tr) || zh_ext_match_pattern(markup, full_tr))
        {
            if (_zh_tags_balanced(full_tr))
            {
                formatted_string parsed = formatted_string::parse_string(full_tr);
                zh_audit_check_leak("formatted", parsed.tostring());
                return parsed;
            }
        }
        // Also try full message/line translator when the entire tagged string translates cleanly
        // and keeps balanced tags (great for "<yellow>Welcome, ...</yellow>", "Found a <white>...</white>.", etc.)
        full_tr = zh_translate_message(markup);
        if (full_tr != markup && _zh_tags_balanced(full_tr))
        {
            // Accept whole-sentence result if it actually reduced English ASCII tokens
            size_t before_alpha = 0, after_alpha = 0;
            bool in_t = false;
            for (char c : markup) { if (c == '<') in_t = true; else if (c == '>') in_t = false; else if (!in_t && ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z'))) ++before_alpha; }
            in_t = false;
            for (char c : full_tr) { if (c == '<') in_t = true; else if (c == '>') in_t = false; else if (!in_t && ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z'))) ++after_alpha; }
            if (after_alpha * 2 <= before_alpha)
            {
                formatted_string parsed = formatted_string::parse_string(full_tr);
                zh_audit_check_leak("formatted", parsed.tostring());
                return parsed;
            }
        }
    }

    formatted_string out;
    out.ops.reserve(fs.ops.size());
    for (const auto &op : fs.ops)
    {
        formatted_string::fs_op copy = op;
        if (copy.type == FSOP_TEXT)
        {
            if (is_keyhelp)
                copy.text = _translate_keyhelp_fragment(copy.text);
            copy.text = zh_translate_text(copy.text);
        }
        out.ops.push_back(std::move(copy));
    }
    zh_audit_check_leak("formatted", out.tostring());
    return out;
}

string zh_translate_message(const string &msg)
{
    if (!zh_ui_active() || msg.empty())
        return msg;

    if (!_has_translatable_ascii(msg))
        return msg;

    const auto &exact = _exact_ui_map();
    auto it = exact.find(msg);
    if (it != exact.end())
        return it->second;

    string ext_hit;
    if (zh_ext_lookup_exact(msg, ext_hit))
        return ext_hit;

    // Intercept monster encounter & nearby alerts BEFORE generic "You %s %s." pattern matcher
    if (_starts_with(msg, "You encounter "))
    {
        string rest = msg.substr(14);
        if (_starts_with(rest, "the ")) rest = rest.substr(4);
        else if (_starts_with(rest, "a ")) rest = rest.substr(2);
        else if (_starts_with(rest, "an ")) rest = rest.substr(3);
        _replace_all(rest, ". It is wielding a ", "，它正手持");
        _replace_all(rest, ". It is wielding an ", "，它正手持");
        _replace_all(rest, ". It is wielding the ", "，它正手持");
        _replace_all(rest, ". It is wielding ", "，它正手持");
        _replace_all(rest, ". He is wielding a ", "，他正手持");
        _replace_all(rest, ". He is wielding an ", "，他正手持");
        _replace_all(rest, ". He is wielding ", "，他正手持");
        _replace_all(rest, ". She is wielding a ", "，她正手持");
        _replace_all(rest, ". She is wielding an ", "，她正手持");
        _replace_all(rest, ". She is wielding ", "，她正手持");
        _replace_all(rest, ". They are wielding ", "，它们正手持");
        _replace_all(rest, ". It is wearing a ", "，身着");
        _replace_all(rest, ". It is wearing an ", "，身着");
        _replace_all(rest, ". It is wearing ", "，身着");
        _replace_all(rest, " and wearing a ", "，身着");
        _replace_all(rest, " and wearing an ", "，身着");
        _replace_all(rest, " and wearing ", "，身着");
        _replace_all(rest, ", a ", "、");
        _replace_all(rest, ", an ", "、");
        _replace_all(rest, ", the ", "、");
        _replace_all(rest, " and a ", "和");
        _replace_all(rest, " and an ", "和");
        _replace_all(rest, " and the ", "和");
        _replace_all(rest, " and ", "和");
        string t = _translate_line(rest);
        if (!t.empty() && t.back() == '.') { t.pop_back(); t += "。"; }
        return "你遭遇了" + t;
    }
    if (_ends_with(msg, " is nearby!"))
        return _translate_line(msg.substr(0, msg.size() - 11)) + " 就在附近！";
    if (_ends_with(msg, " are nearby!"))
        return _translate_line(msg.substr(0, msg.size() - 12)) + " 就在附近！";
    if (_ends_with(msg, " nearby!") && msg != "There are monsters nearby!")
        return _translate_line(msg.substr(0, msg.size() - 8)) + "就在附近！";

    // Intercept door & standing-feature messages BEFORE generic "You %s %s." pattern matcher
    if (msg == "You open the door.")
        return "你打开了门。";
    if (msg == "You close the door.")
        return "你关上了门。";
    if (_starts_with(msg, "You open ") || _starts_with(msg, "You close "))
    {
        const bool is_open = _starts_with(msg, "You open ");
        string rest = msg.substr(is_open ? 9 : 10);
        if (_starts_with(rest, "the ")) rest = rest.substr(4);
        else if (_starts_with(rest, "an ")) rest = rest.substr(3);
        else if (_starts_with(rest, "a ")) rest = rest.substr(2);
        _replace_all(rest, "huge runed gate", "巨型符文闸门");
        _replace_all(rest, "large runed gate", "大型符文闸门");
        _replace_all(rest, "huge gate", "巨型闸门");
        _replace_all(rest, "large gate", "大型闸门");
        _replace_all(rest, "runed gate", "符文闸门");
        _replace_all(rest, "sealed gate", "封印闸门");
        _replace_all(rest, "translucent gate", "半透明闸门");
        _replace_all(rest, "clear gate", "透明闸门");
        _replace_all(rest, "huge runed door", "巨型符文门");
        _replace_all(rest, "large runed door", "大型符文门");
        _replace_all(rest, "huge door", "巨门");
        _replace_all(rest, "large door", "大门");
        _replace_all(rest, "runed door", "符文门");
        _replace_all(rest, "sealed door", "封印门");
        _replace_all(rest, "translucent door", "半透明门");
        _replace_all(rest, "clear door", "透明门");
        _replace_all(rest, "gate", "闸门");
        _replace_all(rest, "door", "门");
        string t = _translate_line(rest);
        if (!t.empty() && t.back() == '.') { t.pop_back(); t += "。"; }
        return string(is_open ? "你打开了" : "你关上了") + t;
    }
    if (_starts_with(msg, "There is "))
    {
        string rest = msg.substr(9);
        if (_starts_with(rest, "an ")) rest = rest.substr(3);
        else if (_starts_with(rest, "a ")) rest = rest.substr(2);
        _replace_all(rest, " here.", "。");
        _replace_all(rest, " here", "");
        _replace_all(rest, "在此处。", "。");
        _replace_all(rest, "在此处", "");
        _replace_all(rest, "stone staircase leading down", "座通往下一层的石梯");
        _replace_all(rest, "stone staircase leading up", "座通往上一层的石梯");
        _replace_all(rest, "staircase leading out of the dungeon", "座通往地牢外部的楼梯");
        _replace_all(rest, "escape hatch in the floor", "道地板向下逃生活板门");
        _replace_all(rest, "escape hatch in the ceiling", "道天花板向上逃生活板门");
        _replace_all(rest, "fountain of sparkling water", "座闪耀魔泉");
        _replace_all(rest, "fountain of clear blue water", "座清澈泉水");
        _replace_all(rest, "dry fountain", "座干涸喷泉");
        _replace_all(rest, "stone arch", "座石拱门");
        _replace_all(rest, "open door", "扇敞开的门");
        _replace_all(rest, "closed door", "扇关闭的门");
        _replace_all(rest, "granite statue", "座花岗岩雕像");
        string t = _translate_line(rest);
        if (!t.empty() && t.back() == '.') { t.pop_back(); t += "。"; }
        if (_starts_with(t, "座") || _starts_with(t, "扇") || _starts_with(t, "道"))
            return "这里有一" + t;
        return "这里有" + t;
    }

    if (zh_ext_match_pattern(msg, ext_hit))
        return ext_hit;

    string out = msg;

    if (out.find("for a list of commands and other information.") != string::npos)
        return "按 <w>?</w> 查看命令列表与游戏帮助。";

    // Common prompt suffix: "(<w>?</w> for menu, <w>Esc</w> to quit/cancel)"
    if (out.find("for menu, ") != string::npos)
    {
        _replace_all(out, "(<w>?</w> for menu, <w>Esc</w> to quit)", "（按 <w>?</w> 打开菜单，按 <w>Esc</w> 退出）");
        _replace_all(out, "(<w>?</w> for menu, <w>Esc</w> to cancel)", "（按 <w>?</w> 打开菜单，按 <w>Esc</w> 取消）");
    }

    // Handle coloured dungeon entry greeting: "<yellow>Welcome[, back], Name the Species Job.</yellow>..."
    if (_starts_with(out, "<yellow>Welcome, ") || _starts_with(out, "<yellow>Welcome back, "))
    {
        const bool is_back = _starts_with(out, "<yellow>Welcome back, ");
        const size_t prefix_len = is_back ? strlen("<yellow>Welcome back, ") : strlen("<yellow>Welcome, ");
        size_t close_pos = out.find("</yellow>", prefix_len);
        string core = (close_pos == string::npos) ? out.substr(prefix_len)
                                                  : out.substr(prefix_len, close_pos - prefix_len);
        string tail = (close_pos == string::npos) ? "" : out.substr(close_pos + strlen("</yellow>"));
        if (!core.empty() && core.back() == '.')
            core.pop_back();
        size_t the_p = core.find(" the ");
        if (the_p != string::npos)
        {
            string head = core.substr(0, the_p);
            string role = _translate_species_job_tokens(core.substr(the_p + 5));
            role = zh_translate_player_title(role);
            core = head + " · " + role;
        }
        else
            core = _translate_species_job_tokens(core);
        if (!tail.empty())
        {
            _replace_all(tail, "[Hints]", "[提示模式]");
            _replace_all(tail, "[Tutorial]", "[新手教程]");
            _replace_all(tail, "[Sprint]", "[地牢冲刺]");
            _replace_all(tail, "[Descent]", "[无尽深渊]");
            _replace_all(tail, "Custom seed: ", "自定义种子：");
        }
        return string("<yellow>") + (is_back ? "欢迎回来，" : "欢迎，") + core + "。</yellow>" + tail;
    }

    // Zoom feedback
    if (_starts_with(out, "Zooming to "))
        return "视野缩放至 " + out.substr(11);

    // Spell library acquisition: "You add the spell <X> to your library."
    if (_starts_with(out, "You add the spell ") && out.find(" to your library.") != string::npos)
    {
        size_t endp = out.find(" to your library.");
        string sp = out.substr(18, endp - 18);
        return "你已将法术「" + _translate_line(sp) + "」收录至法术库。";
    }

    // Standing on a dungeon feature: "There is a <feature> here."
    if (_starts_with(out, "There is a ") || _starts_with(out, "There is an "))
    {
        string rest = _starts_with(out, "There is an ") ? out.substr(12) : out.substr(11);
        _replace_all(rest, " here.", "。");
        _replace_all(rest, " here", "");
        _replace_all(rest, "stone staircase leading down", "座通往下一层的石梯");
        _replace_all(rest, "stone staircase leading up", "座通往上一层的石梯");
        _replace_all(rest, "staircase leading out of the dungeon", "座通往地牢外部的楼梯");
        _replace_all(rest, "escape hatch in the floor", "道地板向下逃生活板门");
        _replace_all(rest, "escape hatch in the ceiling", "道天花板向上逃生活板门");
        _replace_all(rest, "fountain of sparkling water", "座闪耀魔泉");
        _replace_all(rest, "fountain of clear blue water", "座清澈泉水");
        _replace_all(rest, "dry fountain", "座干涸喷泉");
        _replace_all(rest, "stone arch", "座石拱门");
        _replace_all(rest, "open door", "扇敞开的门");
        _replace_all(rest, "closed door", "扇关闭的门");
        _replace_all(rest, "granite statue", "座花岗岩雕像");
        return "这里有一" + _translate_line(rest);
    }

    // Comprehensive dungeon discovery ("Found ...")
    if (_starts_with(out, "Found "))
    {
        string rest = out.substr(6);
        string rest_trimmed = trimmed_string(rest);
        // Handle colour-tag split prefix segments like "Found a <white>staircase...</white>."
        if (rest_trimmed == "a" || rest_trimmed == "an" || rest_trimmed == "the")
            return "发现了";
        if (_starts_with(rest, "a "))
            rest = rest.substr(2);
        else if (_starts_with(rest, "an "))
            rest = rest.substr(3);
        else if (_starts_with(rest, "the "))
            rest = rest.substr(4);
        // Strip English articles hidden right after opening colour tags (e.g. "<white>a ...")
        _replace_all(rest, ">a ", ">");
        _replace_all(rest, ">an ", ">");
        _replace_all(rest, ">the ", ">");
        _replace_all(rest, " and a ", "和");
        _replace_all(rest, " and an ", "和");
        _replace_all(rest, " and the ", "和");
        _replace_all(rest, " and ", "和");
        _replace_all(rest, ", a ", "、");
        _replace_all(rest, ", an ", "、");
        _replace_all(rest, ", the ", "、");
        _replace_word(rest, "knobbly", "多节");
        _replace_word(rest, "curved", "弯曲");
        _replace_word(rest, "crooked", "弯折");
        _replace_word(rest, "jewelled", "镶宝");
        _replace_word(rest, "smoking", "冒烟");
        _replace_word(rest, "twisted", "扭曲");
        _replace_word(rest, "staff", "法杖");
        _replace_all(rest, "staircases leading out of the dungeon", "座通往地牢外部的楼梯");
        _replace_all(rest, "staircase leading out of the dungeon", "座通往地牢外部的楼梯");
        _replace_all(rest, "stone staircases leading down", "座通往下一层的石梯");
        _replace_all(rest, "stone staircase leading down", "座通往下一层的石梯");
        _replace_all(rest, "stone staircases leading up", "座通往上一层的石梯");
        _replace_all(rest, "stone staircase leading up", "座通往上一层的石梯");
        _replace_all(rest, "escape hatches in the floor", "道地板向下逃生活板门");
        _replace_all(rest, "escape hatch in the floor", "道地板向下逃生活板门");
        _replace_all(rest, "escape hatches in the ceiling", "道天花板向上逃生活板门");
        _replace_all(rest, "escape hatch in the ceiling", "道天花板向上逃生活板门");
        _replace_all(rest, "closed clear doors", "扇透明关闭门");
        _replace_all(rest, "closed clear door", "扇透明关闭门");
        _replace_all(rest, "runed doors", "扇符文封印门");
        _replace_all(rest, "runed door", "扇符文封印门");
        _replace_all(rest, "closed doors", "扇关闭的门");
        _replace_all(rest, "closed door", "扇关闭的门");
        _replace_all(rest, "open doors", "扇敞开的门");
        _replace_all(rest, "open door", "扇敞开的门");
        _replace_all(rest, "fountain of sparkling water", "座闪耀魔泉");
        _replace_all(rest, "fountain of clear blue water", "座清澈泉水");
        _replace_all(rest, "dry fountain", "座干涸喷泉");
        _replace_all(rest, "granite statue", "座花岗岩雕像");
        _replace_all(rest, "stone arch", "座石拱门");
        _replace_all(rest, "antique weapon shop", "家古董武器店");
        _replace_all(rest, "antique armour shop", "家古董护甲店");
        _replace_all(rest, "general store", "家杂货商店");
        _replace_all(rest, "distillery", "家药水工坊");
        _replace_all(rest, "book shop", "家魔法书店");
        _replace_all(rest, "jewellery shop", "家饰品商店");
        _replace_all(rest, "altar of ", "座神明祭坛（供奉");
        _replace_word(rest, "stairs", "座楼梯");
        _replace_word(rest, "stair", "座楼梯");
        _replace_word(rest, "shops", "家商店");
        _replace_word(rest, "shop", "家商店");
        _replace_word(rest, "altars", "座神明祭坛");
        _replace_word(rest, "altar", "座神明祭坛");
        _replace_word(rest, "portals", "座传送门");
        _replace_word(rest, "portal", "座传送门");
        _replace_word(rest, "transporters", "座传送阵");
        _replace_word(rest, "transporter", "座传送阵");
        _replace_word(rest, "fountains", "座喷泉");
        _replace_word(rest, "fountain", "座喷泉");
        _replace_word(rest, "items", "件物品");
        _replace_word(rest, "item", "件物品");
        _replace_word(rest, "one", "一");
        _replace_word(rest, "two", "两");
        _replace_word(rest, "three", "三");
        _replace_word(rest, "four", "四");
        _replace_word(rest, "five", "五");
        _replace_word(rest, "six", "六");
        _replace_word(rest, "seven", "七");
        _replace_word(rest, "eight", "八");
        _replace_word(rest, "nine", "九");
        _replace_word(rest, "ten", "十");
        _replace_word(rest, "some", "一些");
        _replace_all(rest, " and ", "和");
        _replace_all(rest, " 座", "座");
        _replace_all(rest, " 家", "家");
        _replace_all(rest, " 扇", "扇");
        _replace_all(rest, " 道", "道");
        _replace_all(rest, " 件", "件");
        rest = _translate_line(rest);
        if (_starts_with(rest, "座") || _starts_with(rest, "扇") || _starts_with(rest, "道") || _starts_with(rest, "家"))
            rest = "一" + rest;
        if (rest.find("（供奉") != string::npos && rest.find("）") == string::npos)
        {
            if (!rest.empty() && rest.back() == '.')
            {
                rest.pop_back();
                rest += "）。";
            }
            else
                rest += "）";
        }
        else if (!rest.empty() && rest.back() == '.')
        {
            rest.pop_back();
            rest += "。";
        }
        return "发现了" + rest;
    }

    auto _zh_tail = [](string s) -> string {
        if (_starts_with(s, "the ")) s = s.substr(4);
        else if (_starts_with(s, "a ")) s = s.substr(2);
        else if (_starts_with(s, "an ")) s = s.substr(3);
        _replace_all(s, " but do no damage.", "，但未能造成伤害。");
        _replace_all(s, " but does no damage.", "，但未能造成伤害。");
        string t = _translate_line(s);
        if (!t.empty() && t.back() == '.')
        {
            t.pop_back();
            t += "。";
        }
        return t;
    };

    if (_starts_with(out, "You encounter "))
        return "你遭遇了" + _zh_tail(out.substr(14));
    if (_ends_with(out, " is nearby!"))
        return _zh_tail(out.substr(0, out.size() - 11)) + " 就在附近！";
    if (_ends_with(out, " are nearby!"))
        return _zh_tail(out.substr(0, out.size() - 12)) + " 就在附近！";
    if (_starts_with(out, "You see here "))
        return "你看到脚下有" + _zh_tail(out.substr(13));
    if (_starts_with(out, "Things that are here:"))
        return "脚下的物品：";
    if (_starts_with(out, "You pick up "))
    {
        string rest = out.substr(12);
        _replace_all(rest, " and begin reading...", "，并开始研读……");
        return "你拾取了" + _zh_tail(rest);
    }
    if (_starts_with(out, "You drop "))
        return "你丢弃了" + _zh_tail(out.substr(9));
    if (_starts_with(out, "You finish putting on "))
        return "你穿上了" + _zh_tail(out.substr(22));
    if (_starts_with(out, "You finish taking off "))
        return "你脱下了" + _zh_tail(out.substr(22));
    if (_starts_with(out, "You open the door."))
        return "你打开了门。";
    if (_starts_with(out, "You close the door."))
        return "你关上了门。";
    if (_starts_with(out, "You climb downwards."))
        return "你沿着楼梯向下走去。";
    if (_starts_with(out, "You climb upwards."))
        return "你沿着楼梯向上走去。";
    if (_starts_with(out, "You now have "))
        return "你现在拥有" + _zh_tail(out.substr(13));
    if (_starts_with(out, "You have reached level "))
        return "你升到了 " + out.substr(23);
    if (_starts_with(out, "You hit "))
        return "你击中了" + _zh_tail(out.substr(8));
    if (_starts_with(out, "You slash "))
        return "你斩中了" + _zh_tail(out.substr(10));
    if (_starts_with(out, "You slice "))
        return "你劈中了" + _zh_tail(out.substr(10));
    if (_starts_with(out, "You stab "))
        return "你刺中了" + _zh_tail(out.substr(9));
    if (_starts_with(out, "You puncture "))
        return "你刺穿了" + _zh_tail(out.substr(13));
    if (_starts_with(out, "You skewer "))
        return "你贯穿了" + _zh_tail(out.substr(11));
    if (_starts_with(out, "You strike "))
        return "你重击了" + _zh_tail(out.substr(11));
    if (_starts_with(out, "You cleave "))
        return "你劈砍了" + _zh_tail(out.substr(11));
    if (_starts_with(out, "You bludgeon "))
        return "你重锤了" + _zh_tail(out.substr(13));
    if (_starts_with(out, "You butcher "))
        return "你重创了" + _zh_tail(out.substr(12));
    if (_starts_with(out, "Your bite misses "))
        return "你的撕咬落空，未能击中" + _zh_tail(out.substr(17));
    if (_starts_with(out, "Your kick misses "))
        return "你的踢击落空，未能击中" + _zh_tail(out.substr(17));
    if (_starts_with(out, "Your punch misses "))
        return "你的拳击落空，未能击中" + _zh_tail(out.substr(18));
    if (_starts_with(out, "Your headbutt misses "))
        return "你的头槌落空，未能击中" + _zh_tail(out.substr(21));
    if (out.find(" is almost dead.") != string::npos)
    {
        _replace_all(out, " is almost dead.", "已奄奄一息。");
        if (_starts_with(out, "The ")) out = out.substr(4);
        return _translate_line(out);
    }
    if (out.find(" is severely wounded.") != string::npos)
    {
        _replace_all(out, " is severely wounded.", "受了重伤。");
        if (_starts_with(out, "The ")) out = out.substr(4);
        return _translate_line(out);
    }
    if (out.find(" is heavily wounded.") != string::npos)
    {
        _replace_all(out, " is heavily wounded.", "伤势沉重。");
        if (_starts_with(out, "The ")) out = out.substr(4);
        return _translate_line(out);
    }
    if (out.find(" is moderately wounded.") != string::npos)
    {
        _replace_all(out, " is moderately wounded.", "受了中等伤害。");
        if (_starts_with(out, "The ")) out = out.substr(4);
        return _translate_line(out);
    }
    if (out.find(" is lightly wounded.") != string::npos)
    {
        _replace_all(out, " is lightly wounded.", "受了轻伤。");
        if (_starts_with(out, "The ")) out = out.substr(4);
        return _translate_line(out);
    }
    if (_starts_with(out, "You barely miss "))
        return "你差一点就击中了" + _zh_tail(out.substr(16));
    if (_starts_with(out, "You closely miss "))
        return "你的攻击险些击中" + _zh_tail(out.substr(17));
    if (_starts_with(out, "You completely miss "))
        return "你的攻击完全落空，未能击中" + _zh_tail(out.substr(20));
    if (_starts_with(out, "You miss "))
        return "你未能击中" + _zh_tail(out.substr(9));
    if (_starts_with(out, "You kill "))
        return "你击杀了" + _zh_tail(out.substr(9));
    if (_starts_with(out, "You destroy "))
        return "你摧毁了" + _zh_tail(out.substr(12));
    if (_starts_with(out, "You block "))
        return "你格挡了" + _zh_tail(out.substr(10));
    if (_starts_with(out, "You dodge "))
        return "你闪避了" + _zh_tail(out.substr(10));
    if (_starts_with(out, "You drink ") || _starts_with(out, "You quaff "))
        return "你饮用了" + _zh_tail(out.substr(10));
    if (_starts_with(out, "You read "))
        return "你阅读了" + _zh_tail(out.substr(9));
    if (_starts_with(out, "You cast "))
        return "你施放了" + _zh_tail(out.substr(9));
    if (_starts_with(out, "You throw "))
        return "你投掷了" + _zh_tail(out.substr(10));
    if (_starts_with(out, "You fire "))
        return "你发射了" + _zh_tail(out.substr(9));
    if (_starts_with(out, "There is "))
        return "这里有" + _translate_line(out.substr(9));
    if (_starts_with(out, "There are "))
        return "这里有" + _translate_line(out.substr(10));
    if (_ends_with(out, " comes into view."))
        return _translate_line(out.substr(0, out.size() - 17)) + " 出现在视野中。";
    if (_ends_with(out, " wakes up."))
        return _translate_line(out.substr(0, out.size() - 10)) + " 惊醒了。";
    if (_ends_with(out, " notices you."))
        return _translate_line(out.substr(0, out.size() - 13)) + " 发现了你。";
    if (_ends_with(out, " shouts!"))
        return _translate_line(out.substr(0, out.size() - 8)) + " 发出了怒吼！";
    if (_ends_with(out, " dies!"))
        return _translate_line(out.substr(0, out.size() - 6)) + " 倒下了！";
    if (_ends_with(out, " is killed!"))
        return _translate_line(out.substr(0, out.size() - 11)) + " 被击杀了！";
    if (out.find(" but does no damage.") != string::npos)
        _replace_all(out, " but does no damage.", "，但未能造成伤害。");
    if (out.find(" but do no damage.") != string::npos)
        _replace_all(out, " but do no damage.", "，但未能造成伤害。");
    if (out.find(" barely misses you") != string::npos)
    {
        _replace_all(out, " barely misses you", " 差一点就击中你");
        out = _translate_line(out);
    }
    if (out.find(" hits you") != string::npos)
    {
        _replace_all(out, " hits you", " 击中了你");
        out = _translate_line(out);
    }
    if (out.find(" bites you") != string::npos)
    {
        _replace_all(out, " bites you", " 咬中了你");
        out = _translate_line(out);
    }
    if (out.find(" claws you") != string::npos)
    {
        _replace_all(out, " claws you", " 抓伤了你");
        out = _translate_line(out);
    }
    if (out.find(" strikes you") != string::npos)
    {
        _replace_all(out, " strikes you", " 重击了你");
        out = _translate_line(out);
    }
    if (out.find(" punches you") != string::npos)
    {
        _replace_all(out, " punches you", " 挥拳击中了你");
        out = _translate_line(out);
    }
    if (out.find(" mauls you") != string::npos)
    {
        _replace_all(out, " mauls you", " 撕咬重创了你");
        out = _translate_line(out);
    }
    if (out.find(" closely misses you") != string::npos)
    {
        _replace_all(out, " closely misses you", " 险些击中你");
        out = _translate_line(out);
    }
    if (out.find(" completely misses you") != string::npos)
    {
        _replace_all(out, " completely misses you", " 完全未能击中你");
        out = _translate_line(out);
    }
    if (out.find(" misses you") != string::npos)
    {
        _replace_all(out, " misses you", " 未能击中你");
        out = _translate_line(out);
    }
    if (out.find(" blocks your attack") != string::npos)
    {
        _replace_all(out, " blocks your attack", " 格挡了你的攻击");
        out = _translate_line(out);
    }
    if (_starts_with(out, "The ") && out.size() > 4 && static_cast<unsigned char>(out[4]) >= 0x80)
        out = out.substr(4);
    if (_starts_with(out, "A ") && out.size() > 2 && static_cast<unsigned char>(out[2]) >= 0x80)
        out = out.substr(2);
    if (_starts_with(out, "An ") && out.size() > 3 && static_cast<unsigned char>(out[3]) >= 0x80)
        out = out.substr(3);
    if (out.find("击中了你") != string::npos || out.find("咬中了你") != string::npos
        || out.find("抓伤了你") != string::npos || out.find("重击了你") != string::npos
        || out.find("挥拳击中了你") != string::npos || out.find("撕咬重创了你") != string::npos
        || out.find("险些击中你") != string::npos || out.find("差一点就击中你") != string::npos
        || out.find("未能击中你") != string::npos || out.find("格挡了你的攻击") != string::npos)
    {
        _replace_all(out, " the ", "");
        if (_starts_with(out, "The "))
            out = out.substr(4);
        return out;
    }
    if (_starts_with(out, "Your ") && out.find(" skill increases to level ") != string::npos)
    {
        _replace_all(out, "Your ", "你的");
        _replace_all(out, " skill increases to level ", "技能提升至 ");
        _replace_all(out, "!", " 级！");
        return _translate_line(out);
    }
    if (_starts_with(out, "Ouch! That really hurt!"))
        return "哎哟！这一击伤得很重！";
    if (_starts_with(out, "Low hitpoint warning!"))
        return "生命值过低警告！";
    if (_starts_with(out, "HP restored."))
        return "生命值已回满。";
    if (_starts_with(out, "Magic restored."))
        return "魔力值已回满。";
    if (_starts_with(out, "Done exploring."))
        return "本层已探索完毕。";
    if (_starts_with(out, "Done waiting."))
        return "休息恢复完成。";
    if (_starts_with(out, "Partly explored"))
        return "部分区域尚无法到达，自动探索暂停。";
    if (_starts_with(out, "You feel better."))
        return "你感觉好多了。";
    if (_starts_with(out, "You start resting."))
        return "你开始休息恢复。";
    if (_starts_with(out, "Exploring..."))
        return "正在自动探索……";
    if (_starts_with(out, "You can't wield "))
    {
        string rest = out.substr(16);
        if (_starts_with(rest, "your ")) rest = rest.substr(5);
        return "你无法装备" + _translate_line(rest);
    }
    if (_starts_with(out, "You unwield "))
    {
        string rest = out.substr(12);
        if (_starts_with(rest, "your ")) rest = rest.substr(5);
        string zh = _translate_line(rest);
        if (!zh.empty() && zh.back() == '.') zh.replace(zh.size() - 1, 1, "。");
        return "你卸下了" + zh;
    }
    if (_starts_with(out, "You wield "))
    {
        string rest = out.substr(10);
        if (_starts_with(rest, "your ")) rest = rest.substr(5);
        string zh = _translate_line(rest);
        if (!zh.empty() && zh.back() == '.') zh.replace(zh.size() - 1, 1, "。");
        return "你装备了" + zh;
    }
    if (_starts_with(out, "You are not wielding "))
        return "你当前并未装备武器。";
    if (_starts_with(out, "You have no "))
        return "你没有" + _translate_line(out.substr(12));
    if (_starts_with(out, "There are no monsters in sight!"))
        return "视野内没有敌人！";
    if (_starts_with(out, "There are monsters nearby!"))
        return "附近有敌人出没！";
    if (_starts_with(out, "You can't reach "))
        return "你无法到达那里。";

    _replace_all(out, " and begin reading...", "，并开始研读……");
    out = _translate_line(out);
    if (_starts_with(out, "The ") && out.size() > 4 && static_cast<unsigned char>(out[4]) >= 0x80)
        out = out.substr(4);
    else if (_starts_with(out, "A ") && out.size() > 2 && static_cast<unsigned char>(out[2]) >= 0x80)
        out = out.substr(2);
    else if (_starts_with(out, "An ") && out.size() > 3 && static_cast<unsigned char>(out[3]) >= 0x80)
        out = out.substr(3);
    _cleanup_zh_residuals(out);
    zh_audit_check_leak("message", out);
    return out;
}

// ============================================================================
// External Structured Chinese Dictionary Engine (dat/zh/*.tsv)
// ============================================================================
namespace {

static thread_local int s_zh_ext_depth = 0;

struct ZhDepthGuard
{
    ZhDepthGuard() { ++s_zh_ext_depth; }
    ~ZhDepthGuard() { --s_zh_ext_depth; }
};

struct ZhPatternEntry
{
    vector<string> literals; // N+1 literal segments around N placeholders
    vector<int> arg_order;   // unused; placeholders are 1..N in literals order
    string zh_tmpl;          // uses {1}, {2}, ...
    size_t min_len = 0;
};

struct ZhDictStore
{
    bool loaded = false;
    unordered_map<string, string> mprf_templates; // exact printf fmt -> zh {1}{2} template
    unordered_map<string, string> mon_events;     // exact event -> zh event
    unordered_map<string, string> god_events;     // exact event -> zh event
    unordered_map<string, string> yesno_map;      // exact prompt -> zh prompt
    unordered_map<string, string> exact_all;      // exact plain sentences (0-arg mprf + ui + yesno)
    unordered_map<string, string> entities_lc;    // lowercase entity -> zh
    vector<pair<string, string>> multiword_entities_sorted; // longest-first for safe inline replacement
    // Pattern matcher buckets keyed by first 3 chars of literals[0] ("" bucket for leading %s patterns)
    unordered_map<string, vector<ZhPatternEntry>> pattern_buckets;
    vector<ZhPatternEntry> leading_var_patterns;

    static string unescape_tsv(const string &s)
    {
        string r;
        r.reserve(s.size());
        for (size_t i = 0; i < s.size(); ++i)
        {
            if (s[i] == '\\' && i + 1 < s.size())
            {
                char n = s[++i];
                if (n == 'n') r.push_back('\n');
                else if (n == 't') r.push_back('\t');
                else if (n == 'r') r.push_back('\r');
                else if (n == '\\') r.push_back('\\');
                else { r.push_back('\\'); r.push_back(n); }
            }
            else
                r.push_back(s[i]);
        }
        return r;
    }

    static string to_lower_ascii(const string &s)
    {
        string r = s;
        for (char &c : r)
            if (c >= 'A' && c <= 'Z') c = static_cast<char>(c - 'A' + 'a');
        return r;
    }

    static bool split_printf_literals(const string &fmt, vector<string> &lits)
    {
        lits.clear();
        string cur;
        size_t i = 0;
        const size_t n = fmt.size();
        int placeholders = 0;
        while (i < n)
        {
            if (fmt[i] == '%')
            {
                if (i + 1 < n && fmt[i + 1] == '%')
                {
                    cur.push_back('%');
                    i += 2;
                    continue;
                }
                size_t j = i + 1;
                while (j < n && (fmt[j] == '-' || fmt[j] == '+' || fmt[j] == '0'
                                 || fmt[j] == ' ' || fmt[j] == '#'))
                    ++j;
                while (j < n && ((fmt[j] >= '0' && fmt[j] <= '9') || fmt[j] == '*'))
                    ++j;
                if (j < n && fmt[j] == '.')
                {
                    ++j;
                    while (j < n && ((fmt[j] >= '0' && fmt[j] <= '9') || fmt[j] == '*'))
                        ++j;
                }
                while (j < n && (fmt[j] == 'h' || fmt[j] == 'l' || fmt[j] == 'z'
                                 || fmt[j] == 'j' || fmt[j] == 't'))
                    ++j;
                if (j >= n)
                    return false;
                char spec = fmt[j];
                if (spec == 's' || spec == 'd' || spec == 'i' || spec == 'u'
                    || spec == 'x' || spec == 'X' || spec == 'o' || spec == 'f'
                    || spec == 'F' || spec == 'e' || spec == 'E' || spec == 'g'
                    || spec == 'G' || spec == 'c' || spec == 'p')
                {
                    lits.push_back(cur);
                    cur.clear();
                    ++placeholders;
                    i = j + 1;
                    continue;
                }
                return false;
            }
            cur.push_back(fmt[i++]);
        }
        lits.push_back(cur);
        return placeholders > 0;
    }

    void register_pattern(const string &en_fmt, const string &zh_tmpl)
    {
        vector<string> lits;
        if (!split_printf_literals(en_fmt, lits))
            return;
        // Require substantive alphabetic literal content so ultra-generic catch-all templates
        // like "You %s %s.", "The %s %s %s.", "It %s %s.", "You %s %s!" NEVER hijack
        // arbitrary unmatched sentences and turn them into mixed Chinese+English!
        size_t total_lit = 0;
        size_t alpha_lit = 0;
        string all_words_lc;
        for (const auto &l : lits)
        {
            total_lit += l.size();
            for (char c : l)
            {
                if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z'))
                {
                    ++alpha_lit;
                    all_words_lc.push_back((c >= 'A' && c <= 'Z') ? static_cast<char>(c - 'A' + 'a') : c);
                }
                else
                    all_words_lc.push_back(' ');
            }
            all_words_lc.push_back(' ');
        }
        if (total_lit < 6 || alpha_lit < 5)
            return;
        // Skip ambiguous adjacent placeholders with empty separator
        for (size_t i = 1; i + 1 < lits.size(); ++i)
            if (lits[i].empty())
                return;
        // Reject patterns whose literal words consist ONLY of tiny pronouns/articles/prepositions
        // (e.g. "You %s %s.", "The %s %s %s!", "Your %s %s.", "%s %s in %s.", "%s %s the %s.")
        bool has_content_word = false;
        size_t pos = 0;
        while (pos < all_words_lc.size())
        {
            while (pos < all_words_lc.size() && all_words_lc[pos] == ' ') ++pos;
            size_t end = pos;
            while (end < all_words_lc.size() && all_words_lc[end] != ' ') ++end;
            if (end > pos)
            {
                string w = all_words_lc.substr(pos, end - pos);
                if (w != "you" && w != "your" && w != "the" && w != "a" && w != "an"
                    && w != "it" && w != "its" && w != "in" && w != "on" && w != "at"
                    && w != "to" && w != "of" && w != "with" && w != "into" && w != "and")
                {
                    has_content_word = true;
                    break;
                }
            }
            pos = end;
        }
        if (!has_content_word)
            return;

        ZhPatternEntry pe;
        pe.literals = std::move(lits);
        pe.zh_tmpl = zh_tmpl;
        pe.min_len = total_lit;

        if (pe.literals[0].size() >= 3)
            pattern_buckets[pe.literals[0].substr(0, 3)].push_back(std::move(pe));
        else if (pe.literals[0].empty() && pe.literals.size() >= 2 && pe.literals[1].size() >= 4)
            leading_var_patterns.push_back(std::move(pe));
    }

    void load_tsv(const char *rel_path,
                  const std::function<void(const string &, const string &)> &cb)
    {
        string full = datafile_path(rel_path, false);
        if (full.empty())
            return;
        FILE *fp = fopen_u(full.c_str(), "rb");
        if (!fp)
            return;
        string content;
        char buf[8192];
        size_t nread = 0;
        while ((nread = fread(buf, 1, sizeof(buf), fp)) > 0)
            content.append(buf, nread);
        fclose(fp);

        size_t pos = 0;
        while (pos < content.size())
        {
            size_t nl = content.find('\n', pos);
            string line = (nl == string::npos) ? content.substr(pos)
                                               : content.substr(pos, nl - pos);
            pos = (nl == string::npos) ? content.size() : nl + 1;
            if (!line.empty() && line.back() == '\r')
                line.pop_back();
            if (line.empty() || line[0] == '#')
                continue;
            size_t tab = line.find('\t');
            if (tab == string::npos)
                continue;
            string k = unescape_tsv(line.substr(0, tab));
            string v = unescape_tsv(line.substr(tab + 1));
            if (!k.empty() && !v.empty())
                cb(k, v);
        }
    }

    void ensure_loaded()
    {
        if (loaded)
            return;

        load_tsv("zh/entities.tsv", [&](const string &k, const string &v) {
            string lc = to_lower_ascii(k);
            entities_lc[lc] = v;
        });

        // If called before Android AAssetManager / crawl_dir is ready, retry later.
        if (entities_lc.empty())
            return;
        loaded = true;

        // Build sorted multi-word entity table (longest first, >= 6 chars) for safe fallback
        multiword_entities_sorted.reserve(entities_lc.size());
        for (const auto &kv : entities_lc)
        {
            if (kv.first.size() >= 6 && kv.first.find(' ') != string::npos)
                multiword_entities_sorted.push_back(kv);
        }
        std::sort(multiword_entities_sorted.begin(), multiword_entities_sorted.end(),
                  [](const pair<string, string> &a, const pair<string, string> &b) {
                      return a.first.size() > b.first.size();
                  });

        load_tsv("zh/mprf_templates.tsv", [&](const string &k, const string &v) {
            mprf_templates[k] = v;
            if (k.find('%') == string::npos)
                exact_all[k] = v;
            else
                register_pattern(k, v);
        });

        load_tsv("zh/mon_events.tsv", [&](const string &k, const string &v) {
            mon_events[k] = v;
        });

        load_tsv("zh/god_events.tsv", [&](const string &k, const string &v) {
            god_events[k] = v;
            if (k.find('%') == string::npos && !k.empty() && k[0] != ' ' && k[0] != '\'')
                exact_all[k] = v;
        });

        load_tsv("zh/yesno.tsv", [&](const string &k, const string &v) {
            yesno_map[k] = v;
            if (k.find('%') == string::npos)
                exact_all[k] = v;
            else
                register_pattern(k, v);
        });

        load_tsv("zh/ui_exact.tsv", [&](const string &k, const string &v) {
            if (k.find('%') == string::npos)
                exact_all[k] = v;
            else
                register_pattern(k, v);
        });

        // Sort pattern buckets longest literal first so more specific patterns win
        auto cmp_pat = [](const ZhPatternEntry &a, const ZhPatternEntry &b) {
            return a.min_len > b.min_len;
        };
        for (auto &kv : pattern_buckets)
            std::sort(kv.second.begin(), kv.second.end(), cmp_pat);
        std::sort(leading_var_patterns.begin(), leading_var_patterns.end(), cmp_pat);
    }
};

static ZhDictStore &zh_dicts()
{
    static ZhDictStore store;
    store.ensure_loaded();
    return store;
}

static string zh_substitute_numbered(const string &zh_tmpl, const vector<string> &args)
{
    string out;
    out.reserve(zh_tmpl.size() + 32);
    for (size_t i = 0; i < zh_tmpl.size(); ++i)
    {
        if (zh_tmpl[i] == '{' && i + 2 < zh_tmpl.size()
            && zh_tmpl[i + 1] >= '1' && zh_tmpl[i + 1] <= '9')
        {
            size_t j = i + 1;
            int idx = 0;
            while (j < zh_tmpl.size() && zh_tmpl[j] >= '0' && zh_tmpl[j] <= '9')
            {
                idx = idx * 10 + (zh_tmpl[j] - '0');
                ++j;
            }
            if (j < zh_tmpl.size() && zh_tmpl[j] == '}' && idx >= 1
                && static_cast<size_t>(idx) <= args.size())
            {
                out += args[idx - 1];
                i = j;
                continue;
            }
        }
        out.push_back(zh_tmpl[i]);
    }
    return out;
}

static bool zh_match_one_pattern(const ZhPatternEntry &pe, const string &input, vector<string> &caps)
{
    if (input.size() < pe.min_len)
        return false;
    const auto &lits = pe.literals;
    const size_t n_caps = lits.size() - 1;
    // Check prefix & suffix first (fast reject)
    if (!lits[0].empty())
    {
        if (input.size() < lits[0].size() || input.compare(0, lits[0].size(), lits[0]) != 0)
            return false;
    }
    const string &suf = lits.back();
    if (!suf.empty())
    {
        if (input.size() < suf.size()
            || input.compare(input.size() - suf.size(), suf.size(), suf) != 0)
            return false;
    }
    caps.clear();
    caps.reserve(n_caps);
    size_t pos = lits[0].size();
    const size_t end_limit = input.size() - suf.size();
    for (size_t i = 1; i < n_caps; ++i)
    {
        const string &sep = lits[i];
        size_t found = input.find(sep, pos);
        if (found == string::npos || found + sep.size() > end_limit)
            return false;
        caps.push_back(input.substr(pos, found - pos));
        pos = found + sep.size();
    }
    if (pos > end_limit)
        return false;
    caps.push_back(input.substr(pos, end_limit - pos));
    return true;
}

static bool zh_lookup_entity_lc(const ZhDictStore &ds, const string &lc, string &out)
{
    auto it = ds.entities_lc.find(lc);
    if (it != ds.entities_lc.end())
    {
        out = it->second;
        return true;
    }
    // Try stripping simple English plural forms
    if (lc.size() > 4 && lc.compare(lc.size() - 3, 3, "ies") == 0)
    {
        string sg = lc.substr(0, lc.size() - 3) + "y";
        it = ds.entities_lc.find(sg);
        if (it != ds.entities_lc.end()) { out = it->second; return true; }
    }
    if (lc.size() > 3 && lc.compare(lc.size() - 2, 2, "es") == 0)
    {
        string sg = lc.substr(0, lc.size() - 2);
        it = ds.entities_lc.find(sg);
        if (it != ds.entities_lc.end()) { out = it->second; return true; }
    }
    if (lc.size() > 2 && lc.back() == 's' && lc[lc.size() - 2] != 's')
    {
        string sg = lc.substr(0, lc.size() - 1);
        it = ds.entities_lc.find(sg);
        if (it != ds.entities_lc.end()) { out = it->second; return true; }
    }
    return false;
}

} // anonymous namespace

static bool zh_ext_lookup_exact(const string &s, string &out)
{
    if (!zh_ui_active() || s.empty() || s_zh_ext_depth > 3)
        return false;
    const auto &ds = zh_dicts();
    auto it = ds.exact_all.find(s);
    if (it != ds.exact_all.end())
    {
        out = it->second;
        return true;
    }
    // Also check trimmed version preserving surrounding spaces
    size_t l = 0;
    while (l < s.size() && s[l] == ' ') ++l;
    size_t r = s.size();
    while (r > l && s[r - 1] == ' ') --r;
    if (l > 0 || r < s.size())
    {
        string trimmed = s.substr(l, r - l);
        it = ds.exact_all.find(trimmed);
        if (it != ds.exact_all.end())
        {
            out = s.substr(0, l) + it->second + s.substr(r);
            return true;
        }
    }
    return false;
}

static bool zh_ext_match_pattern(const string &s, string &out)
{
    if (!zh_ui_active() || s.size() < 5 || s_zh_ext_depth > 3)
        return false;
    ZhDepthGuard guard;
    const auto &ds = zh_dicts();
    vector<string> caps;

    auto try_list = [&](const vector<ZhPatternEntry> &vec) -> bool {
        for (const auto &pe : vec)
        {
            if (zh_match_one_pattern(pe, s, caps))
            {
                for (string &c : caps)
                    c = zh_translate_vformat_arg(c);
                out = zh_substitute_numbered(pe.zh_tmpl, caps);
                _cleanup_zh_residuals(out);
                return true;
            }
        }
        return false;
    };

    if (s.size() >= 3)
    {
        auto bit = ds.pattern_buckets.find(s.substr(0, 3));
        if (bit != ds.pattern_buckets.end() && try_list(bit->second))
            return true;
    }
    if (try_list(ds.leading_var_patterns))
        return true;
    return false;
}

static string zh_ext_replace_entities_in_line(const string &s)
{
    if (!zh_ui_active() || s.empty() || s_zh_ext_depth > 3)
        return s;
    const auto &ds = zh_dicts();
    if (ds.entities_lc.empty())
        return s;

    // Fast path: whole trimmed string is an entity
    string hit = zh_translate_entity_phrase(s);
    if (hit != s && !_has_translatable_ascii(hit))
        return hit;

    // Inline replacement of multi-word entities (case-insensitive word boundaries, tag-safe)
    string out = s;
    string lc = ZhDictStore::to_lower_ascii(out);
    int replacements = 0;
    for (const auto &kv : ds.multiword_entities_sorted)
    {
        if (replacements >= 6)
            break;
        size_t pos = lc.find(kv.first);
        while (pos != string::npos)
        {
            const size_t end = pos + kv.first.size();
            bool left_ok = (pos == 0) || !_is_ascii_word_char(out[pos - 1]);
            // Also match regular English plural forms ("ball pythons", "orc warriors", "liches")
            size_t match_len = kv.first.size();
            bool right_ok = (end >= out.size()) || !_is_ascii_word_char(out[end]);
            if (!right_ok && end + 1 <= out.size() && (out[end] == 's' || out[end] == 'S')
                && (end + 1 >= out.size() || !_is_ascii_word_char(out[end + 1])))
            {
                right_ok = true;
                match_len = kv.first.size() + 1;
            }
            else if (!right_ok && end + 2 <= out.size()
                     && (out[end] == 'e' || out[end] == 'E')
                     && (out[end + 1] == 's' || out[end + 1] == 'S')
                     && (end + 2 >= out.size() || !_is_ascii_word_char(out[end + 2])))
            {
                right_ok = true;
                match_len = kv.first.size() + 2;
            }
            if (left_ok && right_ok && !_inside_markup_tag(out, pos))
            {
                out.replace(pos, match_len, kv.second);
                lc = ZhDictStore::to_lower_ascii(out);
                ++replacements;
                pos = lc.find(kv.first, pos + kv.second.size());
            }
            else
                pos = lc.find(kv.first, pos + kv.first.size());
        }
    }
    return out;
}

string zh_translate_entity_phrase(const string &phrase)
{
    if (!zh_ui_active() || phrase.empty() || s_zh_ext_depth > 4)
        return phrase;
    if (!_has_translatable_ascii(phrase))
        return phrase;

    ZhDepthGuard guard;
    const auto &ds = zh_dicts();

    // Preserve leading/trailing whitespace & terminal sentence punctuation (so "2 ball pythons." matches!)
    size_t l = 0, r = phrase.size();
    while (l < r && phrase[l] == ' ') ++l;
    while (r > l && phrase[r - 1] == ' ') --r;
    string lead = phrase.substr(0, l);
    string trail = phrase.substr(r);
    string core = phrase.substr(l, r - l);
    if (core.size() > 1 && (core.back() == '.' || core.back() == '!' || core.back() == '?' || core.back() == ','))
    {
        char p = core.back();
        core.pop_back();
        if (p == '.') trail = string("。") + trail;
        else if (p == '!') trail = string("！") + trail;
        else if (p == '?') trail = string("？") + trail;
        else trail = string("，") + trail;
    }
    if (core.empty())
        return phrase;

    // Preserve wrapping single <colour>...</colour> tag
    if (core.front() == '<')
    {
        size_t close_open = core.find('>');
        size_t open_close = core.rfind("</");
        if (close_open != string::npos && open_close != string::npos
            && open_close > close_open && core.back() == '>')
        {
            string open_tag = core.substr(0, close_open + 1);
            string inner = core.substr(close_open + 1, open_close - close_open - 1);
            string close_tag = core.substr(open_close);
            return lead + open_tag + zh_translate_entity_phrase(inner) + close_tag + trail;
        }
    }

    // Pronouns & tiny words
    string lc_raw = ZhDictStore::to_lower_ascii(core);
    if (lc_raw == "you") return lead + "你" + trail;
    if (lc_raw == "your") return lead + "你的" + trail;
    if (lc_raw == "yourself") return lead + "你自己" + trail;
    if (lc_raw == "it") return lead + "它" + trail;
    if (lc_raw == "its") return lead + "它的" + trail;
    if (lc_raw == "itself") return lead + "它自己" + trail;
    if (lc_raw == "he" || lc_raw == "him") return lead + "他" + trail;
    if (lc_raw == "his") return lead + "他的" + trail;
    if (lc_raw == "himself") return lead + "他自己" + trail;
    if (lc_raw == "she" || lc_raw == "her") return lead + "她" + trail;
    if (lc_raw == "herself") return lead + "她自己" + trail;
    if (lc_raw == "they" || lc_raw == "them") return lead + "它们" + trail;
    if (lc_raw == "their") return lead + "它们的" + trail;
    if (lc_raw == "something") return lead + "某个身影" + trail;
    if (lc_raw == "nothing") return lead + "无物" + trail;
    if (lc_raw == "nowhere") return lead + "无处" + trail;
    if (lc_raw == "here") return lead + "这里" + trail;
    if (lc_raw == "there") return lead + "那里" + trail;
    if (lc_raw == "yes") return lead + "是" + trail;
    if (lc_raw == "no") return lead + "否" + trail;
    if (lc_raw == "ground") return lead + "地面" + trail;
    if (lc_raw == "water") return lead + "水面" + trail;
    if (lc_raw == "lava") return lead + "岩浆" + trail;
    if (lc_raw == "altar") return lead + "祭坛" + trail;
    if (lc_raw == "wall") return lead + "墙壁" + trail;
    if (lc_raw == "door") return lead + "门" + trail;
    if (lc_raw == "floor") return lead + "地板" + trail;
    if (lc_raw == "air") return lead + "空气" + trail;

    // Exact match in external exact map or entity dict first
    string hit;
    if (zh_ext_lookup_exact(core, hit))
        return lead + hit + trail;
    if (zh_lookup_entity_lc(ds, lc_raw, hit))
        return lead + hit + trail;

    // Strip leading articles / possessives
    string prefix_zh;
    string work = core;
    string work_lc = lc_raw;
    auto strip_prefix = [&](const char *en_p, const char *zh_p) -> bool {
        const size_t n = strlen(en_p);
        if (work_lc.size() > n && work_lc.compare(0, n, en_p) == 0)
        {
            work = work.substr(n);
            work_lc = work_lc.substr(n);
            if (zh_p && *zh_p) prefix_zh += zh_p;
            return true;
        }
        return false;
    };

    if (!strip_prefix("your ", ""))
        if (!strip_prefix("the ", ""))
            if (!strip_prefix("an ", ""))
                if (!strip_prefix("a ", ""))
                    if (!strip_prefix("some ", ""))
                        if (!strip_prefix("its ", "它的"))
                            if (!strip_prefix("his ", "他的"))
                                strip_prefix("her ", "她的");

    // Trailing possessive 's / s'
    string suffix_zh;
    if (work.size() > 2 && work.compare(work.size() - 2, 2, "'s") == 0)
    {
        work = work.substr(0, work.size() - 2);
        work_lc = work_lc.substr(0, work_lc.size() - 2);
        suffix_zh = "的";
    }
    else if (work.size() > 2 && work.compare(work.size() - 2, 2, "s'") == 0)
    {
        work = work.substr(0, work.size() - 1);
        work_lc = work_lc.substr(0, work_lc.size() - 1);
        suffix_zh = "的";
    }

    // Check possessive mid-phrase: "X's Y"
    size_t poss_mid = work.find("'s ");
    if (poss_mid != string::npos && poss_mid > 0 && poss_mid + 3 < work.size())
    {
        string owner = zh_translate_entity_phrase(work.substr(0, poss_mid));
        string owned = zh_translate_entity_phrase(work.substr(poss_mid + 3));
        return lead + prefix_zh + owner + "的" + owned + suffix_zh + trail;
    }

    // Direct lookup after stripping articles
    if (zh_lookup_entity_lc(ds, work_lc, hit))
        return lead + prefix_zh + hit + suffix_zh + trail;

    // Leading quantity ("3 potions of curing") or enchantment ("+1 dagger", "-2 club")
    string num_prefix;
    {
        size_t i = 0;
        if (i < work.size() && (work[i] == '+' || work[i] == '-'))
            ++i;
        size_t dstart = i;
        while (i < work.size() && work[i] >= '0' && work[i] <= '9')
            ++i;
        if (i > dstart && i < work.size() && work[i] == ' ')
        {
            num_prefix = work.substr(0, i + 1);
            work = work.substr(i + 1);
            work_lc = work_lc.substr(i + 1);
            if (zh_lookup_entity_lc(ds, work_lc, hit))
                return lead + prefix_zh + num_prefix + hit + suffix_zh + trail;
        }
    }

    // Leading common adjectives / brands / monster states
    static const pair<const char *, const char *> kAdjPrefixes[] = {
        {"friendly ", "友方"}, {"summoned ", "召唤的"}, {"charmed ", "魅惑的"},
        {"confused ", "混乱的"}, {"sleeping ", "沉睡的"}, {"fleeing ", "逃跑的"},
        {"berserk ", "狂暴的"}, {"hasted ", "加速的"}, {"slowed ", "减速的"},
        {"invisible ", "隐身的"}, {"spectral ", "幽灵"}, {"cursed ", "被诅咒的"},
        {"uncursed ", ""}, {"blessed ", "受祝福的"}, {"glowing ", "发光的"},
        {"runed ", "符文"}, {"shiny ", "闪亮的"}, {"corroded ", "被腐蚀的"},
        {"damaged ", "破损的"}, {"poisoned ", "淬毒"}, {"flaming ", "烈焰"},
        {"freezing ", "寒冰"}, {"draining ", "吸魂"}, {"venomous ", "剧毒"},
        {"vampiric ", "吸血"}, {"vorpal ", "锋锐"}, {"heavy ", "沉重"},
        {"electrocution ", "雷电"}, {"antimagic ", "反魔"}, {"chaotic ", "混沌"},
        {"holy ", "神圣"}, {"unholy ", "邪恶"}, {"demonic ", "恶魔"},
        {"orcish ", "兽人"}, {"elven ", "精灵"}, {"dwarven ", "矮人"},
        {"golden ", "黄金"}, {"silver ", "白银"}, {"iron ", "黑铁"},
        {"steel ", "精钢"}, {"bronze ", "青铜"}, {"crystal ", "水晶"},
        {"ancient ", "远古"}, {"giant ", "巨型"}, {"tiny ", "微型"},
        {"undead ", "亡灵"}, {"shadow ", "暗影"}, {"fire ", "火焰"},
        {"ice ", "寒冰"}, {"frost ", "冰霜"}, {"acid ", "酸液"},
        {"lightning ", "闪电"}, {"storm ", "风暴"}, {"arcane ", "奥术"},
    };
    string adj_zh;
    for (int pass = 0; pass < 3; ++pass)
    {
        bool matched = false;
        for (const auto &ap : kAdjPrefixes)
        {
            const size_t n = strlen(ap.first);
            if (work_lc.size() > n && work_lc.compare(0, n, ap.first) == 0)
            {
                adj_zh += ap.second;
                work = work.substr(n);
                work_lc = work_lc.substr(n);
                matched = true;
                if (zh_lookup_entity_lc(ds, work_lc, hit))
                    return lead + prefix_zh + num_prefix + adj_zh + hit + suffix_zh + trail;
                break;
            }
        }
        if (!matched)
            break;
    }

    // Handle "X of Y" (e.g. "ring of fire", "dagger of flaming", "wand of flame")
    size_t of_pos = work_lc.find(" of ");
    if (of_pos != string::npos && of_pos > 1 && of_pos + 4 < work_lc.size())
    {
        string left_en = work.substr(0, of_pos);
        string right_en = work.substr(of_pos + 4);
        string left_zh, right_zh;
        bool l_ok = zh_lookup_entity_lc(ds, ZhDictStore::to_lower_ascii(left_en), left_zh);
        bool r_ok = zh_lookup_entity_lc(ds, ZhDictStore::to_lower_ascii(right_en), right_zh);
        if (l_ok && r_ok)
            return lead + prefix_zh + num_prefix + adj_zh + right_zh + "之" + left_zh + suffix_zh + trail;
        if (l_ok || r_ok)
        {
            if (!l_ok) left_zh = _translate_items_and_terms(left_en);
            if (!r_ok) right_zh = _translate_items_and_terms(right_en);
            return lead + prefix_zh + num_prefix + adj_zh + right_zh + "之" + left_zh + suffix_zh + trail;
        }
    }

    // Fallback to existing item/term translator (preserves player custom names untouched)
    string fb = _translate_items_and_terms(work);
    if (fb != work || !prefix_zh.empty() || !num_prefix.empty() || !adj_zh.empty() || !suffix_zh.empty())
        return lead + prefix_zh + num_prefix + adj_zh + fb + suffix_zh + trail;

    return phrase;
}

static void _cleanup_zh_residuals(string &s)
{
    if (s.empty() || !_has_translatable_ascii(s))
        return;
    _replace_all(s, " but does no damage.", "，但未能造成伤害。");
    _replace_all(s, " but do no damage.", "，但未能造成伤害。");
    _replace_all(s, " but does no damage", "，但未能造成伤害");
    _replace_all(s, " but do no damage", "，但未能造成伤害");
    _replace_all(s, " and shatters for extra damage", "并碎裂造成额外伤害");
    _replace_all(s, " and shatters,", "并碎裂，");
    _replace_all(s, " with an invisible shield", "用无形护盾");
    _replace_all(s, "... and reflects it back!", "……并将其反弹了回去！");
    _replace_all(s, "... and reflect it back!", "……并将其反弹了回去！");
    _replace_all(s, "There is ", "这里有");
    _replace_all(s, "There are ", "这里有");
    _replace_all(s, "faded座", "一座褪色的");
    _replace_all(s, "未知god", "未知神明");
    _replace_all(s, "Gear:", "装备栏：");
    _replace_all(s, "gear slots", "个装备格");
    _replace_all(s, "(Left/Right/Tab to switch category)", "（点击切换分类）");
    _replace_all(s, "Hand Weapons", "手持武器");
    _replace_all(s, "Armour", "护甲与盾牌");
    _replace_all(s, "Potions", "药水");
    _replace_all(s, "Scrolls", "卷轴");
    _replace_all(s, "Jewellery", "饰品");
    _replace_all(s, "Wands", "魔杖");
    _replace_all(s, "Missiles", "投射物");
    _replace_all(s, "(weapon)", "（手持中）");
    _replace_all(s, "(worn)", "（穿戴中）");
    _replace_all(s, "(go to first with ))", "");
    _replace_all(s, "(go to first with [)", "");
    _replace_all(s, "(go to first with !)", "");
    _replace_all(s, "(go to first with ?)", "");
    _replace_all(s, "(go to first with =)", "");
    _replace_all(s, "(go to first with /)", "");
    _replace_all(s, "[XXX]", "");
    // Scrub stray standalone English particles ONLY when adjacent to a CJK UTF-8 byte (>= 0x80)
    // so legitimate English substrings (e.g. player names or unmapped tokens) are never glued together!
    auto scrub_cjk_article = [&](const char *art) {
        const size_t n = strlen(art);
        size_t pos = 0;
        while ((pos = s.find(art, pos)) != string::npos)
        {
            const bool left_cjk = (pos > 0 && static_cast<unsigned char>(s[pos - 1]) >= 0x80);
            const bool right_cjk = (pos + n < s.size() && static_cast<unsigned char>(s[pos + n]) >= 0x80);
            if (left_cjk || right_cjk)
                s.erase(pos, n);
            else
                pos += n;
        }
    };
    scrub_cjk_article(" the ");
    scrub_cjk_article(" a ");
    scrub_cjk_article(" an ");
    _replace_all(s, "的。", "。");
    _replace_all(s, "了了", "了");
    _replace_all(s, "的的", "的");
    // Convert ASCII terminal punctuation directly after a UTF-8 Chinese char
    if (s.size() >= 4)
    {
        unsigned char prev = static_cast<unsigned char>(s[s.size() - 2]);
        if (prev >= 0x80)
        {
            if (s.back() == '.') { s.pop_back(); s += "。"; }
            else if (s.back() == '!') { s.pop_back(); s += "！"; }
            else if (s.back() == '?') { s.pop_back(); s += "？"; }
        }
    }
}

string zh_translate_vformat_arg(const string &arg)
{
    if (!zh_ui_active() || arg.empty() || s_zh_ext_depth > 4)
        return arg;
    if (!_has_translatable_ascii(arg))
    {
        if (arg == ".") return "。";
        if (arg == "!") return "！";
        if (arg == "!!") return "！！";
        if (arg == "!!!") return "！！！";
        if (arg == "?") return "？";
        return arg;
    }

    ZhDepthGuard guard;
    size_t l = 0, r = arg.size();
    while (l < r && arg[l] == ' ') ++l;
    while (r > l && arg[r - 1] == ' ') --r;
    string core = arg.substr(l, r - l);
    if (core.empty())
        return arg;

    string lc = ZhDictStore::to_lower_ascii(core);

    // 1. English inflection suffixes, copulas, auxiliaries & tiny particles
    if (lc == "s" || lc == "es" || lc == "is" || lc == "are" || lc == "was"
        || lc == "were" || lc == "am" || lc == "be" || lc == "been"
        || lc == "do" || lc == "does" || lc == "did" || lc == "a" || lc == "an"
        || lc == "the")
    {
        return "";
    }
    if (lc == "'s" || lc == "s'")
        return "的";
    if (lc == "have" || lc == "has" || lc == "had")
        return "拥有";
    if (lc == "don't" || lc == "doesn't" || lc == "didn't" || lc == "not")
        return "未能";
    if (lc == "isn't" || lc == "aren't")
        return "并未";
    if (lc == "can't" || lc == "cannot" || lc == "won't")
        return "无法";

    // 2. High-frequency DCSS gameplay verbs, adverbs, directions & sub-clauses
    static const unordered_map<string, string> kArgTokens = {
        // Common verbs (base / 3sg / past / -ing)
        {"hit", "击中"}, {"hits", "击中"}, {"hitting", "击中"},
        {"miss", "未能击中"}, {"misses", "未能击中"},
        {"slash", "挥斩"}, {"slashes", "挥斩"}, {"slashing", "挥斩"},
        {"slice", "劈开"}, {"slices", "劈开"},
        {"stab", "刺中"}, {"stabs", "刺中"}, {"stabbing", "刺击"},
        {"pierce", "穿透"}, {"pierces", "穿透"}, {"pierce through", "穿透"}, {"pierces through", "穿透"},
        {"skewer", "串刺"}, {"skewers", "串刺"},
        {"impale", "贯穿"}, {"impales", "贯穿"},
        {"puncture", "刺穿"}, {"punctures", "刺穿"},
        {"strike", "击中"}, {"strikes", "击中"}, {"struck", "击中"},
        {"smash", "重砸"}, {"smashes", "重砸"},
        {"crush", "碾压"}, {"crushes", "碾压"},
        {"cleave", "劈砍"}, {"cleaves", "劈砍"},
        {"chop", "猛砍"}, {"chops", "猛砍"},
        {"hack", "劈砍"}, {"hacks", "劈砍"},
        {"cut", "割伤"}, {"cuts", "割伤"},
        {"sever", "斩断"}, {"severs", "斩断"},
        {"decapitate", "斩首"}, {"decapitates", "斩首"},
        {"behead", "斩首"}, {"beheads", "斩首"},
        {"bludgeon", "痛击"}, {"bludgeons", "痛击"},
        {"bash", "重击"}, {"bashes", "重击"},
        {"batter", "猛击"}, {"batters", "猛击"},
        {"pummel", "痛殴"}, {"pummels", "痛殴"},
        {"maul", "撕咬重创"}, {"mauls", "撕咬重创"},
        {"butcher", "重创"}, {"butchers", "重创"},
        {"bite", "撕咬"}, {"bites", "撕咬"}, {"biting", "撕咬"},
        {"claw", "抓伤"}, {"claws", "抓伤"}, {"clawing", "抓挠"},
        {"scratch", "抓伤"}, {"scratches", "抓伤"},
        {"whip", "抽打"}, {"whips", "抽打"},
        {"lash", "鞭打"}, {"lashes", "鞭打"},
        {"sting", "蜇伤"}, {"stings", "蜇伤"},
        {"peck", "啄伤"}, {"pecks", "啄伤"},
        {"kick", "踢击"}, {"kicks", "踢击"},
        {"punch", "挥拳击中"}, {"punches", "挥拳击中"},
        {"headbutt", "头槌撞击"}, {"headbutts", "头槌撞击"},
        {"gore", "顶伤"}, {"gores", "顶伤"},
        {"trample", "践踏"}, {"tramples", "践踏"},
        {"burn", "灼烧"}, {"burns", "灼烧"}, {"burning", "燃烧"},
        {"scorch", "炙烤"}, {"scorches", "炙烤"},
        {"freeze", "冻结"}, {"freezes", "冻结"}, {"freezing", "冰冻"},
        {"chill", "寒气侵袭"}, {"chills", "寒气侵袭"},
        {"shock", "电击"}, {"shocks", "电击"},
        {"electrocute", "雷击"}, {"electrocutes", "雷击"},
        {"poison", "使之中毒"}, {"poisons", "使之中毒"},
        {"corrode", "腐蚀"}, {"corrodes", "腐蚀"},
        {"drain", "吸取"}, {"drains", "吸取"}, {"draining", "吸取"},
        {"sap", "削弱"}, {"saps", "削弱"},
        {"steal", "窃取"}, {"steals", "窃取"},
        {"break", "挣脱"}, {"breaks", "挣脱"}, {"broke", "挣脱"},
        {"tighten", "收紧"}, {"tightens", "收紧"},
        {"loosen", "松开"}, {"loosens", "松开"},
        {"release", "松开"}, {"releases", "松开"},
        {"drop", "丢下"}, {"drops", "丢下"}, {"dropping", "丢弃"},
        {"pick up", "拾取"}, {"picks up", "拾取"},
        {"wield", "装备"}, {"wields", "装备"}, {"wielding", "装备"},
        {"unwield", "卸下"}, {"unwields", "卸下"},
        {"wear", "穿戴"}, {"wears", "穿戴"}, {"wearing", "穿戴"},
        {"put on", "戴上"}, {"puts on", "戴上"}, {"putting on", "穿戴"},
        {"take off", "脱下"}, {"takes off", "脱下"}, {"taking off", "脱下"},
        {"remove", "摘下"}, {"removes", "摘下"}, {"removing", "摘下"},
        {"equip", "装备"}, {"equips", "装备"}, {"equipping", "装备"},
        {"open", "打开"}, {"opens", "打开"}, {"opening", "打开"},
        {"close", "关闭"}, {"closes", "关闭"}, {"closing", "关闭"},
        {"shut", "关上"}, {"shuts", "关上"},
        {"climb", "攀爬"}, {"climbs", "攀爬"},
        {"ascend", "登上"}, {"ascends", "登上"},
        {"descend", "走下"}, {"descends", "走下"},
        {"step", "踏入"}, {"steps", "踏入"},
        {"walk", "行走"}, {"walks", "行走"},
        {"move", "移动"}, {"moves", "移动"},
        {"run", "奔跑"}, {"runs", "奔跑"},
        {"dash", "冲刺"}, {"dashes", "冲刺"},
        {"rush", "疾冲"}, {"rushes", "疾冲"},
        {"charge", "冲锋"}, {"charges", "冲锋"},
        {"leap", "纵跃"}, {"leaps", "纵跃"},
        {"jump", "跃起"}, {"jumps", "跃起"},
        {"lunge", "突刺"}, {"lunges", "突刺"},
        {"dive", "潜入"}, {"dives", "潜入"},
        {"sink", "沉入"}, {"sinks", "沉入"},
        {"fall", "跌落"}, {"falls", "跌落"}, {"fell", "跌落"},
        {"plunge", "坠入"}, {"plunges", "坠入"},
        {"tumble", "翻滚跌落"}, {"tumbles", "翻滚跌落"},
        {"fly", "飞翔"}, {"flies", "飞翔"},
        {"float", "漂浮"}, {"floats", "漂浮"},
        {"swim", "游过"}, {"swims", "游过"},
        {"wade", "涉水"}, {"wades", "涉水"},
        {"crawl", "爬行"}, {"crawls", "爬行"},
        {"slither", "蜿蜒滑行"}, {"slithers", "蜿蜒滑行"},
        {"hop", "跳跃"}, {"hops", "跳跃"},
        {"blink", "闪烁"}, {"blinks", "闪烁"},
        {"teleport", "传送"}, {"teleports", "传送"},
        {"vanish", "消失"}, {"vanishes", "消失"},
        {"disappear", "消失"}, {"disappears", "消失"},
        {"appear", "出现"}, {"appears", "出现"},
        {"emerge", "现身"}, {"emerges", "现身"},
        {"erupt", "喷发"}, {"erupts", "喷发"},
        {"explode", "爆炸"}, {"explodes", "爆炸"},
        {"shatter", "碎裂"}, {"shatters", "碎裂"},
        {"crumble", "崩塌"}, {"crumbles", "崩塌"},
        {"melt", "融化"}, {"melts", "融化"},
        {"evaporate", "蒸发"}, {"evaporates", "蒸发"},
        {"dissolve", "消融"}, {"dissolves", "消融"},
        {"glow", "发光"}, {"glows", "发光"},
        {"shine", "闪耀"}, {"shines", "闪耀"},
        {"flash", "闪现"}, {"flashes", "闪现"},
        {"flicker", "闪烁"}, {"flickers", "闪烁"},
        {"flare", "耀燃"}, {"flares", "耀燃"},
        {"pulse", "脉动"}, {"pulses", "脉动"},
        {"throb", "搏动"}, {"throbs", "搏动"},
        {"vibrate", "震动"}, {"vibrates", "震动"},
        {"tremble", "颤抖"}, {"trembles", "颤抖"},
        {"shake", "摇晃"}, {"shakes", "摇晃"},
        {"hum", "嗡鸣"}, {"hums", "嗡鸣"},
        {"sing", "歌唱"}, {"sings", "歌唱"},
        {"whisper", "低语"}, {"whispers", "低语"},
        {"shout", "大喊"}, {"shouts", "大喊"},
        {"scream", "尖叫"}, {"screams", "尖叫"},
        {"roar", "咆哮"}, {"roars", "咆哮"},
        {"bellow", "怒吼"}, {"bellows", "怒吼"},
        {"growl", "低吼"}, {"growls", "低吼"},
        {"hiss", "嘶嘶作响"}, {"hisses", "嘶嘶作响"},
        {"bark", "狂吠"}, {"barks", "狂吠"},
        {"howl", "嚎叫"}, {"howls", "嚎叫"},
        {"laugh", "大笑"}, {"laughs", "大笑"},
        {"cackle", "咯咯怪笑"}, {"cackles", "咯咯怪笑"},
        {"hear", "听到"}, {"hears", "听到"}, {"heard", "听到"},
        {"feel", "感到"}, {"feels", "感到"}, {"felt", "感到"},
        {"see", "看见"}, {"sees", "看见"}, {"saw", "看见"},
        {"notice", "注意到"}, {"notices", "注意到"},
        {"sense", "感应到"}, {"senses", "感应到"},
        {"smell", "闻到"}, {"smells", "闻到"},
        {"taste", "尝到"}, {"tastes", "尝到"},
        {"touch", "触碰"}, {"touches", "触碰"},
        {"learn", "习得"}, {"learns", "习得"}, {"learned", "习得"},
        {"forget", "遗忘"}, {"forgets", "遗忘"},
        {"remember", "记起"}, {"remembers", "记起"},
        {"memorise", "记忆"}, {"memorises", "记忆"}, {"memorising", "记忆"},
        {"cast", "施放"}, {"casts", "施放"}, {"casting", "施法"},
        {"chant", "吟诵"}, {"chants", "吟诵"},
        {"invoke", "祈祷发动"}, {"invokes", "祈祷发动"},
        {"evoke", "激发"}, {"evokes", "激发"},
        {"quaff", "饮用"}, {"quaffs", "饮用"},
        {"drink", "饮用"}, {"drinks", "饮用"},
        {"read", "阅读"}, {"reads", "阅读"}, {"reading", "阅读"},
        {"eat", "吞食"}, {"eats", "吞食"},
        {"devour", "吞噬"}, {"devours", "吞噬"},
        {"swallow", "吞下"}, {"swallows", "吞下"},
        {"spit", "吐出"}, {"spits", "吐出"},
        {"throw", "投掷"}, {"throws", "投掷"},
        {"fire", "发射"}, {"fires", "发射"},
        {"shoot", "射击"}, {"shoots", "射击"},
        {"hurl", "掷出"}, {"hurls", "掷出"},
        {"block", "格挡"}, {"blocks", "格挡"},
        {"dodge", "闪避"}, {"dodges", "闪避"},
        {"evade", "闪避"}, {"evades", "闪避"},
        {"parry", "招架"}, {"parries", "招架"},
        {"deflect", "偏折"}, {"deflects", "偏折"},
        {"reflect", "反弹"}, {"reflects", "反弹"},
        {"repel", "弹开"}, {"repels", "弹开"},
        {"resist", "抵抗"}, {"resists", "抵抗"},
        {"ignore", "无视"}, {"ignores", "无视"},
        {"absorb", "吸收"}, {"absorbs", "吸收"},
        {"heal", "治疗"}, {"heals", "治疗"},
        {"cure", "治愈"}, {"cures", "治愈"},
        {"recover", "恢复"}, {"recovers", "恢复"},
        {"die", "倒下"}, {"dies", "倒下"}, {"died", "死亡"},
        {"perish", "陨落"}, {"perishes", "陨落"},
        {"collapse", "倒塌"}, {"collapses", "倒塌"},
        {"wake", "苏醒"}, {"wakes", "苏醒"},
        {"awaken", "苏醒"}, {"awakens", "苏醒"},
        {"sleep", "沉睡"}, {"sleeps", "沉睡"},
        {"pray", "祈祷"}, {"prays", "祈祷"},
        {"worship", "信仰"}, {"worships", "信仰"},
        {"sacrifice", "献祭"}, {"sacrifices", "献祭"},
        {"abandon", "背弃"}, {"abandons", "背弃"},
        {"desecrate", "亵渎"}, {"desecrates", "亵渎"},
        {"trigger", "触发"}, {"triggers", "触发"},
        {"sound", "拉响"}, {"sounds", "拉响"},
        {"collide", "碰撞"}, {"collides", "碰撞"},
        {"slam", "猛撞"}, {"slams", "猛撞"},
        {"crash", "撞击"}, {"crashes", "撞击"},
        {"push", "推开"}, {"pushes", "推开"},
        {"pull", "拉拽"}, {"pulls", "拉拽"},
        {"yank", "猛拽"}, {"yanks", "猛拽"},
        {"drag", "拖拽"}, {"drags", "拖拽"},
        {"grab", "抓住"}, {"grabs", "抓住"},
        {"constrict", "缠绕"}, {"constricts", "缠绕"},
        {"engulf", "吞没"}, {"engulfs", "吞没"},
        {"conjure", "唤出"}, {"conjures", "唤出"},
        {"summon", "召唤"}, {"summons", "召唤"},
        {"create", "创造"}, {"creates", "创造"},
        {"forge", "锻造"}, {"forges", "锻造"},
        {"banish", "放逐"}, {"banishes", "放逐"},
        {"expel", "驱逐"}, {"expels", "驱逐"},
        {"dispel", "驱散"}, {"dispels", "驱散"},
        {"unravel", "解离"}, {"unravels", "解离"},
        {"curse", "诅咒"}, {"curses", "诅咒"},
        {"bless", "祝福"}, {"blesses", "祝福"},
        {"enchant", "附魔"}, {"enchants", "附魔"},
        {"mutate", "变异"}, {"mutates", "变异"},
        {"transform", "变形"}, {"transforms", "变形"},
        {"revert", "恢复原状"}, {"reverts", "恢复原状"},
        {"meld", "融入"}, {"melds", "融入"},
        {"unmeld", "解除融合"}, {"unmelds", "解除融合"},
        {"detect", "侦测"}, {"detects", "侦测"},
        {"reveal", "显露"}, {"reveals", "显露"},
        {"protect", "保护"}, {"protects", "保护"},
        {"kill", "击杀"}, {"kills", "击杀"},
        {"slay", "斩杀"}, {"slays", "斩杀"},
        {"destroy", "摧毁"}, {"destroys", "摧毁"},
        {"increase", "提升"}, {"increases", "提升"}, {"increased", "提升"},
        {"decrease", "降低"}, {"decreases", "降低"}, {"decreased", "降低"},
        {"rise", "提升"}, {"rises", "提升"}, {"rose", "提升"},
        {"gain", "获得"}, {"gains", "获得"}, {"gained", "获得"},
        {"lose", "失去"}, {"loses", "失去"}, {"lost", "失去"},
        {"siphon", "吸取"}, {"siphons", "吸取"},
        {"leech", "汲取"}, {"leeches", "汲取"},
        {"draw", "汲取"}, {"draws", "汲取"},
        {"speak", "念出"}, {"speaks", "念出"},
        {"utter", "念出"}, {"utters", "念出"},
        {"ignite", "点燃"}, {"ignites", "点燃"},
        {"burst", "迸发"}, {"bursts", "迸发"},
        {"leap", "跃出"}, {"leaps", "跃出"},
        {"spring", "跃出"}, {"springs", "跃出"},
        {"step", "迈步"}, {"steps", "迈步"},
        {"crawl", "爬行"}, {"crawls", "爬行"},
        {"fly", "飞掠"}, {"flies", "飞掠"},
        {"pass", "穿过"}, {"passes", "穿过"},
        {"manage", "设法"}, {"manages", "设法"},
        {"wriggle", "扭动"}, {"wriggles", "扭动"},
        {"squirm", "蠕动"}, {"squirms", "蠕动"},
        {"thrash", "挣扎"}, {"thrashes", "挣扎"},
        {"struggle", "挣扎"}, {"struggles", "挣扎"},
        {"tremble", "震颤"}, {"trembles", "震颤"},
        {"crackle", "噼啪作响"}, {"crackles", "噼啪作响"},
        {"sizzle", "滋滋作响"}, {"sizzles", "滋滋作响"},
        // Adverbs, directions, durations & qualifiers
        {"up", "向上"}, {"down", "向下"}, {"upwards", "向上"}, {"downwards", "向下"},
        {"north", "北方"}, {"south", "南方"}, {"east", "东方"}, {"west", "西方"},
        {"lightly", "轻微地"}, {"moderately", "中度地"}, {"heavily", "沉重地"},
        {"severely", "严重地"}, {"completely", "完全"}, {"barely", "差一点"},
        {"closely", "险些"}, {"narrowly", "险些"}, {"slightly", "微微"},
        {"partly", "部分"}, {"partially", "部分"}, {"almost", "几乎"},
        {"nearly", "几乎"}, {"suddenly", "突然"}, {"slowly", "缓缓"},
        {"quickly", "迅速"}, {"briefly", "短暂"}, {"faintly", "隐约"},
        {"dimly", "微弱地"}, {"brightly", "耀眼地"}, {"loudly", "大声地"},
        {"softly", "轻声地"}, {"quietly", "悄然"}, {"violently", "剧烈地"},
        {"fiercely", "猛烈地"}, {"powerfully", "强力地"}, {"strongly", "强烈地"},
        {"moment", "片刻"}, {"second", "一瞬"}, {"while", "一会儿"},
        {"half of", "半个"}, {"a chunk of", "一大块"},
        {"and shatters,", "并碎裂，"},
        {"and shatters for extra damage", "并碎裂造成额外伤害"},
        {"with an invisible shield", "用无形护盾"},
        {"... and reflects it back!", "……并将其反弹了回去！"},
        {"... and reflect it back!", "……并将其反弹了回去！"},
        {"but does no damage", "，但未能造成伤害"},
        {"but do no damage", "，但未能造成伤害"},
        {"but does no damage.", "，但未能造成伤害。"},
        {"but do no damage.", "，但未能造成伤害。"},
        {"enabled", "开启"}, {"muted", "静音"}, {"disabled", "关闭"},
    };
    auto ait = kArgTokens.find(lc);
    if (ait != kArgTokens.end())
        return ait->second;

    // 3. Prepositional sub-clauses passed as %s (e.g. " with a +0 war axe", " by the blast")
    static const pair<const char *, const char *> kPrepClauses[] = {
        {"with ", "用"}, {"by ", "被"}, {"from ", "从"}, {"into ", "冲入"},
        {"through ", "穿过"}, {"against ", "撞向"}, {"towards ", "朝向"},
        {"at ", "向"}, {"in ", "在"}, {"on ", "在"},
    };
    for (const auto &pc : kPrepClauses)
    {
        const size_t n = strlen(pc.first);
        if (lc.size() > n && lc.compare(0, n, pc.first) == 0)
        {
            string sub = zh_translate_entity_phrase(core.substr(n));
            if (sub != core.substr(n))
                return string(pc.second) + sub;
        }
    }

    // 4. Delegate full noun/entity phrases (and clean up any partial leftovers)
    string ent = zh_translate_entity_phrase(arg);
    if (ent == arg && core.find(' ') != string::npos)
    {
        string tr = zh_translate_message(core);
        if (tr != core)
            ent = tr;
    }
    return ent;
}

string zh_translate_player_title(const string &title)
{
    if (!zh_ui_active() || title.empty())
        return title;

    string t = title;
    // Strip leading "the " / "La " / ", " if caller passed player_title(true)
    if (_starts_with(t, "the ")) t = t.substr(4);
    else if (_starts_with(t, "The ")) t = t.substr(4);
    else if (_starts_with(t, "La ")) t = t.substr(3);
    else if (_starts_with(t, ", ")) t = t.substr(2);

    static const unordered_map<string, string> kTitles = {
        // Fallback / Adventurer
        {"Adventurer", "冒险者"},
        // Fighting
        {"Trooper", "步兵"}, {"Fighter", "战士"}, {"Warrior", "勇士"}, {"Slayer", "屠戮者"}, {"Conqueror", "征服者"},
        {"Hell Knight", "地狱骑士"}, {"Death Knight", "死亡骑士"},
        // Short Blades
        {"Cutter", "利刃手"}, {"Slicer", "切喉手"}, {"Swashbuckler", "游侠剑客"}, {"Cutthroat", "割喉者"}, {"Politician", "暗刃政客"},
        {"Blademaster", "剑圣"},
        // Long Blades
        {"Slasher", "斩击者"}, {"Carver", "断钢手"}, {"Fencer", "剑士"}, {"Swordmaster", "剑术大师"}, {"Swordfish", "剑鱼武士"},
        // Axes
        {"Chopper", "劈斧手"}, {"Cleaver", "裂甲者"}, {"Severer", "断首者"}, {"Executioner", "处刑者"}, {"Axe Maniac", "狂斧魔人"},
        // Maces & Flails
        {"Cudgeller", "挥棍手"}, {"Basher", "重击手"}, {"Bludgeoner", "重锤手"}, {"Shatterer", "粉碎者"}, {"Skullcrusher", "碎颅者"},
        // Polearms
        {"Poker", "挑枪手"}, {"Spear-Bearer", "持矛者"}, {"Impaler", "穿刺者"}, {"Phalangite", "方阵兵"}, {"Prickly Pangolin", "棘甲穿山甲"},
        // Staves
        {"Twirler", "舞棍手"}, {"Cruncher", "震棍手"}, {"Stickfighter", "棍术家"}, {"Pulveriser", "碾骨者"}, {"Chief of Staff", "杖道宗师"},
        // Slings / Ranged / Crossbows / Throwing
        {"Vandal", "投石匪"}, {"Slinger", "投石手"}, {"Whirler", "旋石手"}, {"Slingshot", "飞石手"},
        {"Shooter", "射手"}, {"Skirmisher", "散兵"}, {"Crack Shot", "神枪手"}, {"Master Archer", "神射宗师"},
        {"Bolt Thrower", "弩箭手"}, {"Quickloader", "速装弩手"}, {"Sharpshooter", "精准射手"}, {"Sniper", "狙击手"},
        {"Chucker", "掷物手"}, {"Thrower", "投掷手"}, {"Deadly Accurate", "百步穿杨"}, {"Hawkeye", "鹰眼"}, {"Undying Armoury", "不朽军械库"},
        // Armour & Dodging & Stealth & Shields
        {"Covered", "披甲者"}, {"Protected", "重甲卫士"}, {"Tortoise", "铁甲龟"}, {"Impregnable", "铜墙铁壁"}, {"Invulnerable", "坚不可摧"},
        {"Iron Troll", "钢铁巨魔"}, {"Iron Golem", "钢铁魔像"},
        {"Ducker", "闪身者"}, {"Nimble", "灵巧步者"}, {"Spry", "迅捷游步"}, {"Acrobat", "杂技大师"}, {"Intangible", "虚无幻影"},
        {"Sneak", "潜行者"}, {"Covert", "隐匿者"}, {"Unseen", "无形之影"}, {"Imperceptible", "销声匿迹"}, {"Ninja", "暗影忍者"},
        {"Thief of Divinity", "窃神大盗"},
        {"Miscreant", "恶徒"}, {"Blackguard", "暗袭恶棍"}, {"Backstabber", "背刺者"},
        {"Shield-Bearer", "持盾者"}, {"Blocker", "格挡卫士"}, {"Peltast", "轻盾战士"}, {"Hoplite", "重装盾兵"},
        {"Defender", "守护者"}, {"Polterguardian", "幽灵铁卫"},
        {"Scout", "斥候"}, {"Disarmer", "拆陷手"}, {"Vigilant", "警觉斥候"}, {"Perceptive", "洞察者"}, {"Dungeon Master", "地下城主宰"},
        // Unarmed / Martial Arts / Felid
        {"Ruffian", "恶汉"}, {"Grappler", "摔跤手"}, {"Brawler", "格斗家"}, {"Wrestler", "角力王"},
        {"Insei", "武馆学徒"}, {"Martial Artist", "武术家"}, {"Black Belt", "黑带高手"}, {"Sensei", "武道宗师"}, {"Grand Master", "一代宗师"},
        {"Scratcher", "利爪挠手"}, {"Gouger", "挖目兽"}, {"Ripper", "撕裂者"}, {"Eviscerator", "开膛手"}, {"Sabretooth", "剑齿猛虎"},
        {"Pharaoh", "法老王"}, {"Crusher", "粉碎者"}, {"Kraken", "深海克拉肯"}, {"Yokozuna", "横纲"},
        {"Weightless Champion", "失重拳王"}, {"Herculean", "赫拉克勒斯"},
        // Magic schools
        {"Magician", "魔术师"}, {"Thaumaturge", "奇术师"}, {"Eclecticist", "博法学者"}, {"Sorcerer", "大术士"}, {"Archmage", "大法师"},
        {"Wishgranter", "许愿灵神"}, {"Cogmind", "齿轮智核"}, {"Ascendant", "飞升者"},
        {"Conjurer", "咒法学徒"}, {"Destroyer", "破坏者"}, {"Devastator", "毁灭者"}, {"Ruinous", "崩毁使者"}, {"Annihilator", "湮灭魔导"},
        {"Wallbreaker", "破壁者"},
        {"Vexing", "惑心者"}, {"Jinx", "厄运使"}, {"Bewitcher", "魅惑师"}, {"Maledictor", "诅咒师"}, {"Spellbinder", "缚法大师"},
        {"Faerie Dragon", "仙灵龙"}, {"Siren", "塞壬魅歌"},
        {"Charmwright", "附魔匠"}, {"Infuser", "灌能师"}, {"Anointer", "圣膏师"}, {"Gracecrafter", "恩典匠师"}, {"Miracle Worker", "奇迹行者"},
        {"Caller", "呼唤者"}, {"Summoner", "召唤师"}, {"Convoker", "唤灵使"}, {"Worldbinder", "界域缚者"}, {"Planerender", "裂界宗师"},
        {"Demonologist", "恶魔学家"}, {"Hellbinder", "地狱契主"},
        {"Grave Robber", "盗墓贼"}, {"Reanimator", "复生术士"}, {"Necromancer", "死灵法师"}, {"Thanatomancer", "冥死魔导"},
        {"Necromech", "死灵机甲"}, {"Petite Mort", "微死幻影"}, {"Corpseflower", "尸花妖灵"},
        {"Grasshopper", "跃迁学徒"}, {"Blinker", "闪现行者"}, {"Portalist", "传送门师"}, {"Teletunneler", "瞬移掘道者"}, {"Spatial Maelstrom", "空间漩涡"},
        {"Tinkerer", "巧匠"}, {"Fabricator", "构造师"}, {"Mechanist", "机关师"}, {"Siegecrafter", "攻城匠师"}, {"Architect of Ages", "纪元建筑师"},
        {"Brimstone Smiter", "硫磺重锤"}, {"Titancaster", "泰坦铸师"}, {"Frogwright", "蛙匠"},
        {"Firebug", "玩火者"}, {"Arsonist", "纵火者"}, {"Scorcher", "炽焰法师"}, {"Pyromancer", "烈焰术士"}, {"Infernalist", "炼狱魔导"},
        {"Fire Dragon", "炎龙"}, {"Highly Combustible", "易燃木乃伊"}, {"Molten", "熔岩石像"}, {"Smokeless Flame", "无烟真火"}, {"Fire Storm", "烈焰风暴"},
        {"Chiller", "寒霜学徒"}, {"Frost Mage", "冰霜法师"}, {"Gelid", "极寒使者"}, {"Cryomancer", "寒冰魔导"}, {"Englaciator", "冰河主宰"},
        {"Ice Dragon", "冰龙"}, {"Marid", "水灵魔神"}, {"Polar Vortex", "极地涡旋"},
        {"Gusty", "疾风学徒"}, {"Zephyrmancer", "微风术士"}, {"Stormcaller", "唤雷者"}, {"Cloud Mage", "云岚法师"}, {"Meteorologist", "天象主宰"},
        {"Storm Dragon", "风暴巨龙"}, {"Twister", "龙卷幽灵"},
        {"Digger", "掘地学徒"}, {"Geomancer", "大地术士"}, {"Earth Mage", "土系法师"}, {"Metallomancer", "金石魔导"}, {"Petrodigitator", "岩塑宗师"},
        {"Iron Dragon", "铁龙"},
        {"Apothecary", "药剂师"}, {"Toxicologist", "毒理学家"}, {"Hermetic", "秘术炼金师"}, {"Philosopher", "贤者之石"}, {"Quintessent", "以太炼成师"},
        {"Swamp Dragon", "沼泽毒龙"},
        // Invocations / Evocations / Shapeshifting
        {"Unbeliever", "不信者"}, {"Agnostic", "不可知论者"}, {"Dissident", "异议者"}, {"Heretic", "异端者"}, {"Apostate", "叛教者"},
        {"God-Hated", "神弃之蛙"},
        {"Charlatan", "戏法江湖客"}, {"Prestidigitator", "魔具巧手"}, {"Fetichist", "圣物驭使"}, {"Evocator", "激发宗师"}, {"Ex Machina", "机械降神"},
        {"Changeling", "易形者"}, {"Mimic", "拟态者"}, {"Metamorph", "化形大师"}, {"Skinwalker", "皮行者"},
        // Special species + god titles
        {"Royal Mummy", "黄金法老"}, {"Forbidden One", "禁忌牌神"}, {"Blood Saint", "血之圣徒"}, {"Necrodancer", "死灵舞王"},
        {"Pearl Dragon", "圣珠巨龙"}, {"Rockslime", "岩浆史莱姆"}, {"Black Lotus", "黑莲花"}, {"Nightshade", "暗影龙葵"},
        {"Rolling Thunder", "滚雷战车"}, {"Holy Roller", "圣光滚轮"}, {"Cobgoblin", "玉米机灵"}, {"Laughing Skull", "狂笑骷髅"},
        {"Danse Macabre", "骷髅之舞"}, {"Abyssopelagic", "深渊海怪"}, {"Leviathan", "利维坦"},
        // Conduct titles
        {"Flawless", "无瑕圣者"}, {"True Ascetic", "真苦行僧"}, {"Incurious", "无畏灵猫"}, {"Ruthless", "冷酷速通者"},
        {"Miser", "铁公鸡"}, {"Chaos Fanatic", "混沌狂信者"}, {"Keeper of the Flame", "余烬守护者"}, {"Pinnacle of Evolution", "进化巅峰"},
        {"Who Hides the Stars", "遮星之人"},
    };

    auto it = kTitles.find(t);
    if (it != kTitles.end())
        return it->second;

    // Dynamic compound titles from skill_titles[] templates:
    if (_ends_with(t, " Blade"))
        return zh_translate_entity_phrase(t.substr(0, t.size() - 6)) + "之刃";
    if (_ends_with(t, " Porcupine"))
        return zh_translate_entity_phrase(t.substr(0, t.size() - 10)) + "棘矛手";
    if (_ends_with(t, " Catapult"))
        return zh_translate_entity_phrase(t.substr(0, t.size() - 9)) + "投石机";
    if (_ends_with(t, " Arbalest"))
        return zh_translate_entity_phrase(t.substr(0, t.size() - 9)) + "重弩手";
    if (_ends_with(t, " Ballista"))
        return zh_translate_entity_phrase(t.substr(0, t.size() - 9)) + "弩炮手";
    if (_ends_with(t, " Barricade"))
        return zh_translate_entity_phrase(t.substr(0, t.size() - 10)) + "壁垒";
    if (_starts_with(t, "Marks"))
        return "神射手";
    if (_starts_with(t, "Merry "))
        return "绿林神射";
    if (_starts_with(t, "Placeless "))
        return "无定行者";
    if (_starts_with(t, "Shapeless "))
        return "无形化生";
    if (_ends_with(t, " of Death"))
        return "死神化身";
    if (_ends_with(t, "weight Champion"))
        return "拳击冠军";
    if (_starts_with(t, "Plane "))
        return "位面行者";

    // Fallback to entity / ui_exact lookup (covers god titles too)
    string hit;
    if (zh_ext_lookup_exact(t, hit))
        return hit;
    hit = zh_translate_entity_phrase(t);
    if (hit != t)
        return hit;
    return zh_translate_text(t);
}

template <typename T>
static void _zh_fmt_num(vector<string> &vals, const string &subfmt,
                        bool has_dyn_w, int dyn_w, bool has_dyn_p, int dyn_p, T val)
{
    char buf[128];
    if (has_dyn_w && has_dyn_p) snprintf(buf, sizeof(buf), subfmt.c_str(), dyn_w, dyn_p, val);
    else if (has_dyn_w) snprintf(buf, sizeof(buf), subfmt.c_str(), dyn_w, val);
    else if (has_dyn_p) snprintf(buf, sizeof(buf), subfmt.c_str(), dyn_p, val);
    else snprintf(buf, sizeof(buf), subfmt.c_str(), val);
    vals.push_back(buf);
}

bool zh_try_vformat_message(const char *format, va_list argp, string &out_zh)
{
    if (!zh_ui_active() || !format || !*format)
        return false;

    // Route "Found %s %s." & "There is %s here." through zh_translate_message's rich Chinese measure-word handler.
    if (strcmp(format, "Found %s %s.") == 0 || strcmp(format, "There is %s here.") == 0)
        return false;

    const auto &ds = zh_dicts();
    auto it = ds.mprf_templates.find(format);
    if (it == ds.mprf_templates.end())
        return false;

    const string &zh_tmpl = it->second;
    // Fast path: static template with no % placeholders
    if (strchr(format, '%') == nullptr)
    {
        out_zh = zh_tmpl;
        return true;
    }

    // Safely extract all arguments according to the original English printf format string!
    vector<string> vals;
    const char *p = format;
    while (*p)
    {
        if (*p != '%') { ++p; continue; }
        ++p;
        if (*p == '%') { ++p; continue; }

        const char *spec_start = p - 1;
        // Flags
        while (*p == '-' || *p == '+' || *p == '0' || *p == ' ' || *p == '#') ++p;
        // Width
        bool has_dyn_w = false;
        int dyn_w = 0;
        if (*p == '*') { has_dyn_w = true; dyn_w = va_arg(argp, int); ++p; }
        else { while (*p >= '0' && *p <= '9') ++p; }
        // Precision
        bool has_dyn_p = false;
        int dyn_p = 0;
        if (*p == '.')
        {
            ++p;
            if (*p == '*') { has_dyn_p = true; dyn_p = va_arg(argp, int); ++p; }
            else { while (*p >= '0' && *p <= '9') ++p; }
        }
        // Length modifier
        enum { LEN_NONE, LEN_HH, LEN_H, LEN_L, LEN_LL, LEN_Z, LEN_J, LEN_T } len_mod = LEN_NONE;
        if (*p == 'h') { ++p; if (*p == 'h') { len_mod = LEN_HH; ++p; } else len_mod = LEN_H; }
        else if (*p == 'l') { ++p; if (*p == 'l') { len_mod = LEN_LL; ++p; } else len_mod = LEN_L; }
        else if (*p == 'z') { len_mod = LEN_Z; ++p; }
        else if (*p == 'j') { len_mod = LEN_J; ++p; }
        else if (*p == 't') { len_mod = LEN_T; ++p; }

        char conv = *p;
        if (!conv) return false;
        ++p;

        string subfmt(spec_start, p - spec_start);

        switch (conv)
        {
        case 's': {
            const char *sv = va_arg(argp, const char *);
            string s = sv ? sv : "";
            vals.push_back(zh_translate_vformat_arg(s));
            break;
        }
        case 'c': {
            int cv = va_arg(argp, int);
            char cb[2] = { static_cast<char>(cv), 0 };
            vals.push_back(cb);
            break;
        }
        case 'd':
        case 'i':
            if (len_mod == LEN_LL) _zh_fmt_num(vals, subfmt, has_dyn_w, dyn_w, has_dyn_p, dyn_p, va_arg(argp, long long));
            else if (len_mod == LEN_L) _zh_fmt_num(vals, subfmt, has_dyn_w, dyn_w, has_dyn_p, dyn_p, va_arg(argp, long));
            else if (len_mod == LEN_Z) _zh_fmt_num(vals, subfmt, has_dyn_w, dyn_w, has_dyn_p, dyn_p, va_arg(argp, ssize_t));
            else _zh_fmt_num(vals, subfmt, has_dyn_w, dyn_w, has_dyn_p, dyn_p, va_arg(argp, int));
            break;
        case 'u':
        case 'x':
        case 'X':
        case 'o':
            if (len_mod == LEN_LL) _zh_fmt_num(vals, subfmt, has_dyn_w, dyn_w, has_dyn_p, dyn_p, va_arg(argp, unsigned long long));
            else if (len_mod == LEN_L) _zh_fmt_num(vals, subfmt, has_dyn_w, dyn_w, has_dyn_p, dyn_p, va_arg(argp, unsigned long));
            else if (len_mod == LEN_Z) _zh_fmt_num(vals, subfmt, has_dyn_w, dyn_w, has_dyn_p, dyn_p, va_arg(argp, size_t));
            else _zh_fmt_num(vals, subfmt, has_dyn_w, dyn_w, has_dyn_p, dyn_p, va_arg(argp, unsigned int));
            break;
        case 'f':
        case 'F':
        case 'e':
        case 'E':
        case 'g':
        case 'G':
        case 'a':
        case 'A':
            _zh_fmt_num(vals, subfmt, has_dyn_w, dyn_w, has_dyn_p, dyn_p, va_arg(argp, double));
            break;
        case 'p':
            _zh_fmt_num(vals, subfmt, has_dyn_w, dyn_w, has_dyn_p, dyn_p, va_arg(argp, void *));
            break;
        default:
            return false; // bail out cleanly to standard vsnprintf
        }
    }

    out_zh = zh_substitute_numbered(zh_tmpl, vals);
    _cleanup_zh_residuals(out_zh);
    zh_audit_check_leak("vformat", out_zh);
    return true;
}

string zh_format_monster_event(const string &mon_name, bool possessive, const char *event)
{
    const string m_zh = zh_translate_entity_phrase(mon_name);
    const string ev_str = event ? event : "";
    const auto &ds = zh_dicts();
    auto it = ds.mon_events.find(ev_str);
    if (it != ds.mon_events.end())
    {
        string ev_zh = it->second;
        if (possessive && !_starts_with(ev_zh, "的"))
            return m_zh + "的" + ev_zh;
        return m_zh + ev_zh;
    }
    string fallback_ev = zh_translate_message(ev_str);
    if (possessive)
        return m_zh + "的" + fallback_ev;
    return m_zh + fallback_ev;
}

string zh_format_god_event(const string &god_name, bool possessive, const char *event)
{
    const string g_zh = zh_translate_entity_phrase(god_name);
    const string ev_str = event ? event : "";
    const auto &ds = zh_dicts();
    auto it = ds.god_events.find(ev_str);
    if (it != ds.god_events.end())
    {
        string ev_zh = it->second;
        if (possessive && !_starts_with(ev_zh, "的"))
            return g_zh + "的" + ev_zh;
        return g_zh + ev_zh;
    }
    string fallback_ev = zh_translate_message(ev_str);
    if (possessive)
        return g_zh + "的" + fallback_ev;
    return g_zh + fallback_ev;
}

string zh_translate_yesno_prompt(const string &prompt)
{
    if (!zh_ui_active() || prompt.empty())
        return prompt;
    const auto &ds = zh_dicts();
    string trimmed = prompt;
    while (!trimmed.empty() && trimmed.back() == ' ')
        trimmed.pop_back();
    auto it = ds.yesno_map.find(trimmed);
    if (it != ds.yesno_map.end())
        return it->second;
    string out;
    if (zh_ext_lookup_exact(trimmed, out))
        return out;
    if (zh_ext_match_pattern(trimmed, out))
    {
        if (!_has_translatable_ascii(out))
            return out;
    }

    // Multi-sentence prompt splitter (e.g. "Are you sure you want to leave the Dungeon? This will make you lose the game!")
    // Translates each sentence cleanly so trailing warning clauses NEVER remain in English!
    vector<string> sentences;
    size_t start = 0;
    for (size_t i = 0; i + 1 < trimmed.size(); ++i)
    {
        if ((trimmed[i] == '.' || trimmed[i] == '?' || trimmed[i] == '!')
            && trimmed[i + 1] == ' ')
        {
            sentences.push_back(trimmed.substr(start, i - start + 1));
            start = i + 2;
            while (start < trimmed.size() && trimmed[start] == ' ')
                ++start;
            i = start > 0 ? start - 1 : 0;
        }
    }
    if (!sentences.empty())
    {
        if (start < trimmed.size())
            sentences.push_back(trimmed.substr(start));
        string combined;
        for (const string &sent : sentences)
        {
            string tr;
            auto yit = ds.yesno_map.find(sent);
            if (yit != ds.yesno_map.end())
                tr = yit->second;
            else if (!zh_ext_lookup_exact(sent, tr) && !zh_ext_match_pattern(sent, tr))
                tr = zh_translate_message(sent);
            combined += tr;
        }
        _cleanup_zh_residuals(combined);
        return combined;
    }

    if (!out.empty())
        return out;
    return zh_translate_message(trimmed);
}

string zh_translate_attack_verb(const string &verb)
{
    static const unordered_map<string, string> kVerbs = {
        {"hit", "击中了"}, {"hits", "击中了"},
        {"clumsily bash", "笨拙地砸中了"}, {"clumsily bashes", "笨拙地砸中了"},
        {"puncture", "刺伤了"}, {"punctures", "刺伤了"},
        {"impale", "贯穿了"}, {"impales", "贯穿了"},
        {"spit", "刺穿了"}, {"skewer", "串刺了"}, {"stick", "扎透了"}, {"perforate", "洞穿了"},
        {"slash", "挥斩了"}, {"slashes", "挥斩了"},
        {"slice", "劈伤了"}, {"slices", "劈伤了"},
        {"dice", "切碎了"}, {"fracture", "斩裂了"}, {"carve", "劈砍了"},
        {"shave", "削伤了"}, {"open", "划开了"}, {"cut", "割伤了"}, {"chop", "猛砍了"},
        {"thump", "重击了"}, {"sock", "猛揍了"}, {"bludgeon", "痛击了"}, {"bludgeons", "痛击了"},
        {"shatter", "粉碎了"}, {"splatter", "砸烂了"}, {"crush", "压碎了"}, {"crushes", "压碎了"},
        {"beat", "痛殴了"}, {"hammer", "重锤了"}, {"pound", "猛砸了"}, {"pounds", "猛砸了"},
        {"flatten", "拍扁了"}, {"flog", "鞭笞了"}, {"flogs", "鞭笞了"},
        {"flagellate", "狠抽了"}, {"thrash", "猛抽了"}, {"thrashes", "猛抽了"},
        {"scratch", "抓伤了"}, {"scratches", "抓伤了"},
        {"claw", "利爪撕伤了"}, {"claws", "利爪撕伤了"},
        {"mangle", "撕裂了"}, {"mangles", "撕裂了"},
        {"eviscerate", "开膛破肚地重创了"}, {"eviscerates", "开膛破肚地重创了"},
        {"tentacle-slap", "触手抽打了"}, {"tentacle-slaps", "触手抽打了"},
        {"batter", "猛击了"}, {"batters", "猛击了"},
        {"punch", "挥拳击中了"}, {"punches", "挥拳击中了"},
        {"pummel", "连环痛殴了"}, {"pummels", "连环痛殴了"},
        {"squash", "碾扁了"}, {"squashes", "碾扁了"},
        {"bite", "咬伤了"}, {"bites", "咬伤了"},
        {"sting", "蜇伤了"}, {"stings", "蜇伤了"},
        {"peck", "啄伤了"}, {"pecks", "啄伤了"},
        {"kick", "踢中了"}, {"kicks", "踢中了"},
        {"gore", "顶伤了"}, {"gores", "顶伤了"},
        {"headbutt", "头槌撞中了"}, {"headbutts", "头槌撞中了"},
        {"tail-slap", "尾击抽中了"}, {"tail-slaps", "尾击抽中了"},
        {"trample", "践踏了"}, {"tramples", "践踏了"},
        {"touch", "触碰了"}, {"touches", "触碰了"},
        {"burn", "灼烧了"}, {"burns", "灼烧了"},
        {"freeze", "冻结了"}, {"freezes", "冻结了"},
        {"engulf", "吞没了"}, {"engulfs", "吞没了"},
        {"constrict", "缠绕绞紧了"}, {"constricts", "缠绕绞紧了"},
        {"whip", "抽打中了"}, {"whips", "抽打中了"},
        {"poke", "戳中了"}, {"pokes", "戳中了"},
        {"prod", "捅了"}, {"prods", "捅了"},
        {"slap", "扇了"}, {"slaps", "扇了"},
        {"smack", "掌掴了"}, {"smacks", "掌掴了"},
        {"tickle", "挠了"}, {"tickles", "挠了"},
        {"pinch", "掐了"}, {"pinches", "掐了"},
        {"squeeze", "挤压了"}, {"squeezes", "挤压了"},
        {"elbow", "肘击了"}, {"elbows", "肘击了"},
        {"bonk", "敲中了"}, {"bonks", "敲中了"},
        {"clobber", "痛击了"}, {"clobbers", "痛击了"},
        {"punt", "踢飞了"}, {"punts", "踢飞了"},
        {"buffet", "拍击了"}, {"buffets", "拍击了"},
        {"strangle", "扼住了"}, {"strangles", "扼住了"},
        {"maul", "撕咬重创了"}, {"mauls", "撕咬重创了"},
        {"rend", "撕扯了"}, {"rends", "撕扯了"},
        {"strike", "击中了"}, {"strikes", "击中了"},
        {"smash", "重砸了"}, {"smashes", "重砸了"},
        {"gnaw", "啃咬了"}, {"gnaws", "啃咬了"},
        {"chomp", "狠咬了"}, {"chomps", "狠咬了"},
        {"ram", "冲撞了"}, {"rams", "冲撞了"},
        {"butt", "顶撞了"}, {"butts", "顶撞了"},
        {"lash", "鞭打了"}, {"lashes", "鞭打了"},
        {"attack", "攻击了"}, {"attacks", "攻击了"},
    };
    auto it = kVerbs.find(verb);
    if (it != kVerbs.end())
        return it->second;
    // Strip trailing 's' / 'es' and retry
    if (verb.size() > 3 && verb.compare(verb.size() - 2, 2, "es") == 0)
    {
        it = kVerbs.find(verb.substr(0, verb.size() - 2));
        if (it != kVerbs.end()) return it->second;
    }
    if (verb.size() > 2 && verb.back() == 's')
    {
        it = kVerbs.find(verb.substr(0, verb.size() - 1));
        if (it != kVerbs.end()) return it->second;
    }
    return "击中了";
}

string zh_translate_verb_degree(const string &deg)
{
    if (deg.empty())
        return "";
    string d = deg;
    while (!d.empty() && d.front() == ' ') d.erase(d.begin());
    static const unordered_map<string, string> kDegs = {
        {"like the proverbial pig", "（宛如烤乳猪一般）"},
        {"like a pig", "（宛如穿猪一般）"},
        {"like a kebab", "（宛如串烤肉一般）"},
        {"like a pincushion", "（宛如扎针包一般）"},
        {"like a sieve", "（浑身千疮百孔）"},
        {"'s weak point", "的致命弱点"},
        {"like an onion", "（宛如切洋葱一般）"},
        {"into splinters", "（碎成无数骨片）"},
        {"like the proverbial ham", "（宛如切片火腿一般）"},
        {"like a turkey", "（宛如切烤火鸡一般）"},
        {"like a pillowcase", "（宛如剖开枕套一般）"},
        {"like a ripe choko", "（宛如剖开熟瓜一般）"},
        {"into ribbons", "（碎成布条）"},
        {"like a ham", "（宛如切片火腿一般）"},
        {"into pieces", "（斩成碎片）"},
        {"into a gooey mess", "（砸成一团黏糊）"},
        {"like a grape", "（宛如捏爆葡萄一般）"},
        {"like a drum", "（宛如擂鼓一般）"},
        {"like a gong", "（宛如敲锣一般）"},
        {"like an anvil", "（宛如砸铁砧一般）"},
        {"like a pancake", "（宛如拍扁煎饼一般）"},
        {"mercilessly", "（毫不留情）"},
        {"like the proverbial ant", "（宛如踩扁蚂蚁一般）"},
        {"into fine dust", "（砸成齑粉）"},
        {"like a punching bag", "（宛如沙袋一般）"},
        {"into a pulp", "（打成肉泥）"},
        {"like a ragdoll", "（宛如破布娃娃一般）"},
    };
    auto it = kDegs.find(d);
    if (it != kDegs.end())
        return it->second;
    return "";
}

string zh_translate_sound_verb(const string &verb)
{
    static const unordered_map<string, string> kSounds = {
        {"says", "说道"}, {"shouts", "大喊"}, {"barks", "狂吠"},
        {"howls", "嚎叫"}, {"roars", "咆哮"}, {"screams", "尖叫"},
        {"bellows", "怒吼"}, {"bleats", "咩咩叫"}, {"trills", "颤鸣"},
        {"snorts", "哼叫"}, {"croaks", "呱呱叫"}, {"buzzes", "嗡嗡作响"},
        {"hisses", "嘶嘶作响"}, {"meows", "喵叫"}, {"chirps", "叽喳鸣叫"},
        {"caws", "嘎嘎叫"}, {"squeaks", "吱吱叫"}, {"moos", "哞叫"},
        {"squawks", "呱噪尖叫"}, {"growls", "低吼"}, {"snarls", "龇牙咆哮"},
        {"chitters", "咯咯鸣叫"}, {"whines", "呜咽"}, {"cackles", "咯咯怪笑"},
        {"yells", "叫喊"}, {"cries", "高喊"}, {"wails", "哀嚎"},
        {"shrieks", "尖啸"}, {"mutters", "低声嘟囔"}, {"mumbles", "含糊低语"},
        {"whispers", "低语"}, {"grunts", "低哼"}, {"sniggers", "窃笑"},
    };
    auto it = kSounds.find(verb);
    if (it != kSounds.end())
        return it->second;
    return "喊道";
}

void zh_audit_check_leak(const char *source, const string &text)
{
#ifdef HAOKE_ZH_AUDIT
    if (!zh_ui_active() || text.empty())
        return;
    // Detect >= 3 consecutive ASCII letters outside <colour> tags, excluding technical/legit whitelist
    static const char *const kWhitelist[] = {
        "Copyright", "Crawl DevTeam", "Linley Henzell", "HP", "MP", "AC", "EV", "SH", "XL",
        "Str", "Int", "Dex", "Esc", "Tab", "Ctrl", "Shift", "Alt", "Enter", "Space",
        "PgUp", "PgDn", "0.34.", "gfd259fc", "Haoke", "haoke.org", "GPL", "OFL",
    };
    for (const char *w : kWhitelist)
        if (text.find(w) != string::npos)
            return;

    bool in_tag = false;
    int run = 0;
    int word_count = 0;
    for (size_t i = 0; i <= text.size(); ++i)
    {
        char c = (i < text.size()) ? text[i] : ' ';
        if (c == '<') { in_tag = true; run = 0; continue; }
        if (c == '>') { in_tag = false; run = 0; continue; }
        if (in_tag) continue;
        unsigned char u = static_cast<unsigned char>(c);
        if ((u >= 'a' && u <= 'z') || (u >= 'A' && u <= 'Z'))
        {
            ++run;
        }
        else
        {
            if (run >= 3)
                ++word_count;
            run = 0;
        }
    }
    if (word_count >= 1)
    {
        string clean = text;
        for (char &ch : clean)
            if (ch == '\n' || ch == '\r') ch = ' ';
        if (clean.size() > 220)
            clean.resize(220);
#ifdef __ANDROID__
        __android_log_print(ANDROID_LOG_WARN, "ZH_LEAK", "[%s] %s", source ? source : "?", clean.c_str());
#else
        fprintf(stderr, "[ZH_LEAK][%s] %s\n", source ? source : "?", clean.c_str());
#endif
    }
#else
    (void)source;
    (void)text;
#endif
}
