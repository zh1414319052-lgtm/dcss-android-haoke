/**
 * @file
 * @brief Skill menu.
**/

// this precompiled header must be the first include otherwise
// includes before it will be ignored without any warning in MSVC
#include "AppHdr.h"

#include <cmath>
#include <clocale>

#include "skill-menu.h"

#include "artefact.h"
#include "art-enum.h"
#include "cio.h"
#include "clua.h"
#include "command.h"
#include "describe.h"
#include "english.h" // apostrophise
#include "evoke.h"
#include "god-passive.h" // passive_t::bondage_skill_boost
#include "hints.h"
#include "options.h"
#include "output.h"
#include "religion.h"
#include "state.h"
#include "stringutil.h"
#include "tilefont.h"
#ifdef USE_TILE
 #include "tilepick.h"
 #include "tilereg-crt.h"
#endif
#ifdef USE_TILE_LOCAL
 #include "outer-menu.h"
 #include "tilesdl.h"
 #include "windowmanager.h"
#endif
#include "ui.h"
#include "zh-ui.h"
#include "unwind.h"

using namespace ui;

menu_letter2 SkillMenuEntry::m_letter;
SkillMenu skm;

static string _format_skill_target(int target);

#ifdef USE_TILE_LOCAL
bool SkillTextTileItem::handle_mouse(const wm_mouse_event& me)
{
    if (me.event == wm_mouse_event::PRESS
        && (me.button == wm_mouse_event::LEFT && me.mod & TILES_MOD_SHIFT))
    {
        skill_type sk = skill_type(get_id());
        if (is_invalid_skill(sk))
            return false;

        skm.select(sk, 'A');
        return true;
    }
    else if (me.event == wm_mouse_event::PRESS
        && me.button == wm_mouse_event::RIGHT)
    {
        skill_type sk = skill_type(get_id());
        if (is_invalid_skill(sk))
            return false;
        describe_skill(sk);
        return true;
    }
    else
        return false;
}
#endif

#define NAME_SIZE 20
#define LEVEL_SIZE 5
#define PROGRESS_SIZE 6
#define APTITUDE_SIZE 5
SkillMenuEntry::SkillMenuEntry(coord_def coord)
{
#ifdef USE_TILE_LOCAL
    m_name = new SkillTextTileItem();
#else
    m_name = new TextItem();
#endif

    m_level = new NoSelectTextItem();
    m_progress = new EditableTextItem();
    m_progress->set_editable(false);
    m_aptitude = new FormattedTextItem();
    m_aptitude->allow_highlight(false);

#ifdef USE_TILE_LOCAL
    const int height = skm.get_line_height();
    m_name->set_height(height);
    if (is_set(SKMF_SKILL_ICONS))
    {
        m_level->set_height(height);
        m_progress->set_height(height);
        m_aptitude->set_height(height);
    }
#endif

    skm.add_item(m_name, NAME_SIZE + (is_set(SKMF_SKILL_ICONS) ? 4 : 0), coord);
    m_name->set_highlight_colour(RED);
    skm.add_item(m_level, LEVEL_SIZE, coord);
    skm.add_item(m_progress, PROGRESS_SIZE, coord);
    skm.add_item(m_aptitude, APTITUDE_SIZE, coord);
}

// Public methods
int SkillMenuEntry::get_id()
{
    return m_name->get_id();
}

TextItem* SkillMenuEntry::get_name_item() const
{
    return m_name;
}

skill_type SkillMenuEntry::get_skill() const
{
    return m_sk;
}

static bool _show_skill(skill_type sk, skill_menu_state state)
{
    switch (state)
    {
    case SKM_SHOW_DEFAULT:
        return you.can_currently_train[sk] && (you.should_show_skill[sk]
                                               || you.training[sk])
            || you.skill(sk, 10, false, false);
    case SKM_SHOW_ALL:     return true;
    default:               return false;
    }
}

bool SkillMenuEntry::is_selectable(bool)
{
    if (is_invalid_skill(m_sk))
        return false;

    if (is_set(SKMF_HELP))
        return true;

    if (you.has_mutation(MUT_DISTRIBUTED_TRAINING))
        return false;

    if (mastered())
        return false;

    // if it's visible at this point, it's selectable.
    return true;
}

bool SkillMenuEntry::is_set(int flag) const
{
    return skm.is_set(flag);
}

bool SkillMenuEntry::mastered() const
{
    return (is_set(SKMF_EXPERIENCE) ? skm.get_raw_skill_level(m_sk)
                                    : you.skills[m_sk]) >= MAX_SKILL_LEVEL;
}

void SkillMenuEntry::refresh(bool keep_hotkey)
{
    if (m_sk == SK_TITLE)
        set_title();
    else if (is_invalid_skill(m_sk) || is_useless_skill(m_sk))
        _clear();
    else
    {
        set_name(keep_hotkey);
        set_display();
        if (is_set(SKMF_APTITUDE))
            set_aptitude();
    }
}

void SkillMenuEntry::set_display()
{
    if (m_sk == SK_TITLE)
        set_title();

    if (is_invalid_skill(m_sk))
        return;

    switch (skm.get_state(SKM_VIEW))
    {
    case SKM_VIEW_TRAINING:  set_training();         break;
    case SKM_VIEW_COST:      set_cost();             break;
    case SKM_VIEW_TARGETS:   set_targets();          break;
    case SKM_VIEW_PROGRESS:  set_progress();         break;
    case SKM_VIEW_NEW_LEVEL: set_new_level();        break;
    case SKM_VIEW_POINTS:    set_points();           break;
    default: die("Invalid view state.");
    }
}

void SkillMenuEntry::set_name(bool keep_hotkey)
{
    if (is_invalid_skill(m_sk))
        return;

    if (!keep_hotkey)
        m_name->clear_hotkeys();

    if (is_selectable(keep_hotkey))
    {
        if (!keep_hotkey)
        {
            m_name->add_hotkey(++m_letter);
            m_name->add_hotkey(toupper_safe(m_letter));
        }
        m_name->set_id(m_sk);
        m_name->allow_highlight(true);
    }
    else
    {
        m_name->set_id(-1);
        m_name->allow_highlight(false);
    }

    m_name->set_text(make_stringf("%s %-15s", get_prefix().c_str(),
                                skill_name(m_sk)));
    m_name->set_fg_colour(get_colour());
#ifdef USE_TILE_LOCAL
    if (is_set(SKMF_SKILL_ICONS))
    {
        m_name->clear_tile();
        if (you.skills[m_sk] >= MAX_SKILL_LEVEL)
            m_name->add_tile(tile_def(tileidx_skill(m_sk, TRAINING_MASTERED)));
        else if (you.training[m_sk] == TRAINING_DISABLED)
            m_name->add_tile(tile_def(tileidx_skill(m_sk, TRAINING_INACTIVE)));
        else
            m_name->add_tile(tile_def(tileidx_skill(m_sk, you.train[m_sk])));
    }
#endif
    set_level();
}

void SkillMenuEntry::set_skill(skill_type sk)
{
    m_sk = sk;
    refresh(false);
}

// Private Methods
void SkillMenuEntry::_clear()
{
    m_sk = SK_NONE;

    m_name->set_text("");
    m_level->set_text("");
    m_progress->set_text("");
    m_aptitude->set_text("");

    m_name->set_id(-1);
    m_name->clear_hotkeys();
    m_name->allow_highlight(false);
#ifdef USE_TILE_LOCAL
    if (is_set(SKMF_SKILL_ICONS))
        m_name->clear_tile();
#endif
}
COLOURS SkillMenuEntry::get_colour() const
{
    // Skills being actively trained may get further distinction.
    bool use_bright_colour = you.train[m_sk] == TRAINING_ENABLED
        || you.train[m_sk] == TRAINING_FOCUSED;

    if (is_set(SKMF_HELP))
        return LIGHTGRAY;
    else if (skm.get_state(SKM_LEVEL) == SKM_LEVEL_ENHANCED
             && you.skill(m_sk, 10, true) != you.skill(m_sk, 10, false))
    {
        if (you.skill(m_sk, 10, true) < you.skill(m_sk, 10, false))
            return use_bright_colour ? LIGHTGREEN : GREEN;
        else
            return use_bright_colour ? LIGHTMAGENTA : MAGENTA;
    }
    else if (mastered())
        return YELLOW;
    else if (!you.training[m_sk])
        return DARKGREY;
    else if (you.skill_manual_points[m_sk])
        return LIGHTBLUE;
    else if (you.train[m_sk] == TRAINING_FOCUSED)
        return WHITE;
    else
        return LIGHTGREY;
}

string SkillMenuEntry::get_prefix()
{
    int letter;
    const vector<int> hotkeys = m_name->get_hotkeys();

    if (!hotkeys.empty())
        letter = hotkeys[0];
    else
        letter = ' ';

    const int sign = (!you.can_currently_train[m_sk] || mastered()) ? ' ' :
                                   (you.train[m_sk] == TRAINING_FOCUSED) ? '*' :
                                          you.train[m_sk] ? '+'
                                                          : '-';
    return make_stringf(" %c %c", letter, sign);
}

void SkillMenuEntry::set_aptitude()
{
    string text = "<white>";

    const bool manual = you.skill_manual_points[m_sk] > 0;
    const int apt = species_apt(m_sk, you.species);

    if (apt != 0)
        text += make_stringf("%+d", apt);
    else
        text += make_stringf(" %d", apt);

    text += "</white>";
    if (apt < 10 && apt > -10)
        text += " ";

    if (manual)
    {
        skm.set_flag(SKMF_MANUAL);
        text += "<lightred>+4</lightred>";
    }

    m_aptitude->set_text(text);
}

void SkillMenuEntry::set_level()
{
    int level;
    const bool real = skm.get_state(SKM_LEVEL) != SKM_LEVEL_ENHANCED;

    if (is_set(SKMF_EXPERIENCE))
        level = skm.get_saved_skill_level(m_sk, real);
    else
        level = you.skill(m_sk, 10, real);

    if (mastered())
        m_level->set_text(to_string(level / 10));
    else
        m_level->set_text(make_stringf("%4.1f", level / 10.0));
    m_level->set_fg_colour(get_colour());
}

void SkillMenuEntry::set_new_level()
{
    m_progress->set_editable(false);

    const bool real = skm.get_state(SKM_LEVEL) != SKM_LEVEL_ENHANCED;
    int new_level = 0;
    if (is_set(SKMF_EXPERIENCE) && is_selectable())
    {
        new_level = you.skill(m_sk, 10, real);
        m_progress->set_fg_colour(CYAN);
        if (you.training[m_sk])
            m_progress->set_text(make_stringf("> %4.1f", new_level / 10.0));
        else
            m_progress->set_text(string(PROGRESS_SIZE, ' '));
        return;
    }

    if (is_selectable())
        m_progress->set_text(make_stringf("> %4.1f", new_level / 10.0));
    else
        m_progress->set_text("");

}

void SkillMenuEntry::set_points()
{
    m_progress->set_text(make_stringf("%5d", you.skill_points[m_sk]));
    m_progress->set_fg_colour(LIGHTGREY);
    m_progress->set_editable(false);
}

void SkillMenuEntry::set_progress()
{
    if (mastered())
        m_progress->set_text("");
    else
    {
        m_progress->set_text(make_stringf(" %2d%%",
                                          get_skill_percentage(m_sk)));
    }
    m_progress->set_fg_colour(CYAN);
    m_progress->set_editable(false);
}

EditableTextItem *SkillMenuEntry::get_progress()
{
    return m_progress;
}

void SkillMenuEntry::set_targets()
{
    int target = you.get_training_target(m_sk);
    if (target == 0)
    {
        m_progress->set_text("--");
        m_progress->set_fg_colour(DARKGREY);
    }
    else
    {
        m_progress->set_text(_format_skill_target(target));
        if (target_met(m_sk))
            m_progress->set_fg_colour(DARKGREY); // mainly comes up in wizmode
        else
            m_progress->set_fg_colour(get_colour());
    }
    m_progress->set_editable(true, 4);
}

void SkillMenuEntry::set_title()
{
    m_name->allow_highlight(false);
    m_name->set_text("     Skill");
    m_level->set_text("Level");

    m_name->set_fg_colour(BLUE);
    m_level->set_fg_colour(BLUE);
    m_progress->set_fg_colour(BLUE);

    if (is_set(SKMF_APTITUDE))
        m_aptitude->set_text("<blue>Apt </blue>");

    switch (skm.get_state(SKM_VIEW))
    {
    case SKM_VIEW_TRAINING:  m_progress->set_text("Train"); break;
    case SKM_VIEW_TARGETS:   m_progress->set_text("Target"); break;
    case SKM_VIEW_PROGRESS:  m_progress->set_text("Progr"); break;
    case SKM_VIEW_POINTS:    m_progress->set_text("Points");break;
    case SKM_VIEW_COST:      m_progress->set_text("Cost");  break;
    case SKM_VIEW_NEW_LEVEL: m_progress->set_text("> New"); break;
    default: die("Invalid view state.");
    }
}

void SkillMenuEntry::set_training()
{
    m_progress->set_editable(false);

    if (!you.training[m_sk])
        m_progress->set_text("");
    else
        m_progress->set_text(make_stringf("%2d%%", you.training[m_sk]));
    m_progress->set_fg_colour(BROWN);
}

void SkillMenuEntry::set_cost()
{
    m_progress->set_editable(false);

    if (you.skills[m_sk] == MAX_SKILL_LEVEL)
        return;
    if (you.skill_manual_points[m_sk])
        m_progress->set_fg_colour(LIGHTRED);
    else
        m_progress->set_fg_colour(CYAN);

    auto ratio = scaled_skill_cost(m_sk);
    // Don't let the displayed number go greater than 4 characters
    if (ratio > 0)
        m_progress->set_text(make_stringf("%4.*f", ratio < 100 ? 1 : 0, ratio));
}

SkillMenuSwitch::SkillMenuSwitch(string name, int hotkey) : m_name(name)
{
    add_hotkey(hotkey);
    set_highlight_colour(YELLOW);
}

void SkillMenuSwitch::add(skill_menu_state state)
{
    m_states.push_back(state);
    if (m_states.size() == 1)
        m_state = state;
}
skill_menu_state SkillMenuSwitch::get_state()
{
    return m_state;
}

static bool _any_crosstrained()
{
    for (skill_type sk = SK_FIRST_SKILL; sk < NUM_SKILLS; ++sk)
    {
        // Assumes crosstraining is symmetric; otherwise we should
        // iterate over the result of get_crosstrain_skills and
        // check the levels of *those* skills
        if (you.skill_points[sk]
            && !get_crosstrain_skills(sk).empty())
        {
            // Didn't necessarily boost us by a noticeable amount,
            // but close enough.
            return true;
        }
    }
    return false;
}

static bool _charlatan_bonus()
{
    if (you.unrand_equipped(UNRAND_CHARLATANS_ORB)
        && you.skill(SK_EVOCATIONS, 10, true) > 0)
    {
        return true;
    }
    return false;
}

static bool _hermit_bonus()
{
    if (you.unrand_equipped(UNRAND_HERMITS_PENDANT)
        && you.skill(SK_INVOCATIONS, 10,  true) < 140)
    {
        return true;
    }
    return false;
}

static bool _hermit_penalty()
{
    if (you.unrand_equipped(UNRAND_HERMITS_PENDANT))
    {
        if (you.skill(SK_EVOCATIONS, 10, true) > 0
            || you.skill(SK_INVOCATIONS, 10, true) > 140)
        return true;
    }
    return false;
}

static bool _wildshape_bonus()
{
    if (you.skill(SK_SHAPESHIFTING, 10, true) > 0
        && you.wearing_jewellery(AMU_WILDSHAPE))
    {
        return true;
    }
    return false;
}

string SkillMenuSwitch::get_help()
{
    switch (m_state)
    {
    case SKM_MODE_AUTO:
        return zh_ui_active()
            ? "自动模式：技能会随你的实战使用自动分配经验。"
            : "In automatic mode, skills are trained as you use them.";
    case SKM_MODE_MANUAL:
        return zh_ui_active()
            ? "手动模式：经验值会平均分配到所有已开启的技能上。"
            : "In manual mode, experience is spread evenly across all "
                "activated skills.";
    case SKM_DO_PRACTISE:
        if (skm.is_set(SKMF_SIMPLE))
            return hints_skills_info();
        else if (zh_ui_active())
            return "点击或按对应字母键开关技能修炼；标有「<darkgrey>-</darkgrey>」的技能不会获得经验。";
        else
            return "Press the letter of a skill to choose whether you want to "
                   "practise it. Skills marked with '<darkgrey>-</darkgrey>' "
                   "will not be trained.";
    case SKM_DO_FOCUS:
        if (zh_ui_active())
            return "点击或按对应字母键在 <darkgrey>关闭(-)</darkgrey>、修炼(+) 与 <white>专注(*)</white> 间切换；专注技能获得双倍权重。";
        return "Press the letter of a skill to cycle between "
               "<darkgrey>disabled</darkgrey> (<darkgrey>-</darkgrey>), "
               "enabled (+) and <white>focused</white> (<white>*</white>). "
               "Focused skills train twice as fast relative to others.";
    case SKM_LEVEL_ENHANCED:
    {
        string result;
        if (skm.is_set(SKMF_ENHANCED))
        {
            vector<string> causes;
            if (you.duration[DUR_HEROISM])
                causes.push_back("Heroism");

            if (!you.skill_boost.empty()
                && have_passive(passive_t::bondage_skill_boost))
            {
                causes.push_back(apostrophise(god_name(you.religion))
                                 + " power");
            }
            if (_any_crosstrained())
                causes.push_back("cross-training");
            if (_hermit_bonus())
                causes.push_back("the Hermit's pendant");
            if (_wildshape_bonus())
                causes.push_back("wildshape");
            if (_charlatan_bonus())
                causes.push_back("the Charlatan's Orb");
            if (you.form == transformation::walking_scroll)
                causes.push_back("scribal knowledge");
            if (zh_ui_active())
            {
                result = "受联动训练/护符/神恩加成的技能以<green>绿色</green>标出。";
            }
            else
            {
                result = "Skills enhanced by "
                         + comma_separated_line(causes.begin(), causes.end())
                         + " are in <green>green</green>.";
            }
        }

        if (skm.is_set(SKMF_REDUCED))
        {
            vector<const char *> causes;
            if (player_under_penance(GOD_ASHENZARI))
                causes.push_back("Ashenzari's anger");
            if (_hermit_penalty())
                causes.push_back("the Hermit's pendant");
            if (you.has_bane(BANE_DILETTANTE))
                causes.push_back("the Bane of the Dilettante");
            if (!result.empty())
                result += " ";
            if (zh_ui_active())
            {
                result += "受减益惩罚影响的技能以<magenta>洋红</magenta>标出。";
            }
            else
            {
                result += "Skills reduced by "
                          + comma_separated_line(causes.begin(), causes.end())
                          + " are in <magenta>magenta</magenta>.";
            }
        }

        if (!result.empty())
            return result;
    }
    case SKM_VIEW_TRAINING:
        if (skm.is_set(SKMF_SIMPLE))
            return hints_skill_training_info();
        else if (zh_ui_active())
            return "每项技能分配到的经验值百分比以<brown>暖金色</brown>显示。\n";
        else
            return "The percentage of incoming experience used"
                   " to train each skill is in <brown>brown</brown>.\n";
    case SKM_VIEW_TARGETS:
        if (skm.is_set(SKMF_SIMPLE))
            return hints_skill_targets_info();
        else if (zh_ui_active())
            return "当前已设定的各技能修炼目标。\n";
        else
            return "The current training targets, if any.\n";
    case SKM_VIEW_PROGRESS:
        if (zh_ui_active())
            return "各技能距离升至下一级的当前进度百分比以<cyan>青色</cyan>显示。\n";
        return "The percentage of the progress done before reaching next "
               "level is in <cyan>cyan</cyan>.\n";
    case SKM_VIEW_COST:
    {
        if (skm.is_set(SKMF_SIMPLE))
            return hints_skill_costs_info();

        if (zh_ui_active())
        {
            string result = "提升各技能的相对经验消耗以<cyan>青色</cyan>显示";
            if (skm.is_set(SKMF_MANUAL))
                result += "（若有手册加成则为<lightred>亮红</lightred>）";
            result += "。\n";
            return result;
        }
        string result =
               "The relative cost of raising each skill is in "
               "<cyan>cyan</cyan>";
        if (skm.is_set(SKMF_MANUAL))
        {
            result += " (or <lightred>red</lightred> if enhanced by a "
                      "manual)";
        }
        result += ".\n";
        return result;
    }
    default: return "";
    }
}

string SkillMenuSwitch::get_name(skill_menu_state state)
{
    if (zh_ui_active())
    {
        switch (state)
        {
        case SKM_MODE_AUTO:      return "自动";
        case SKM_MODE_MANUAL:    return "手动";
        case SKM_DO_PRACTISE:    return "修炼";
        case SKM_DO_FOCUS:       return "专精";
        case SKM_SHOW_DEFAULT:   return "常用";
        case SKM_SHOW_ALL:       return "全部技能";
        case SKM_LEVEL_ENHANCED:
            return (skm.is_set(SKMF_ENHANCED) && skm.is_set(SKMF_REDUCED)) ? "修正值" :
                   skm.is_set(SKMF_ENHANCED) ? "加成后" : "减益后";
        case SKM_LEVEL_NORMAL:   return "基础等级";
        case SKM_VIEW_TRAINING:  return "修炼占比";
        case SKM_VIEW_TARGETS:   return "目标";
        case SKM_VIEW_PROGRESS:  return "进度";
        case SKM_VIEW_POINTS:    return "点数";
        case SKM_VIEW_NEW_LEVEL: return "预计等级";
        case SKM_VIEW_COST:      return "经验开销";
        default: break;
        }
    }
    switch (state)
    {
    case SKM_MODE_AUTO:      return "auto";
    case SKM_MODE_MANUAL:    return "manual";
    case SKM_DO_PRACTISE:    return "train";
    case SKM_DO_FOCUS:       return "focus";
    case SKM_SHOW_DEFAULT:   return "useful";
    case SKM_SHOW_ALL:       return "all";
    case SKM_LEVEL_ENHANCED:
        return (skm.is_set(SKMF_ENHANCED)
                && skm.is_set(SKMF_REDUCED)) ? "modified" :
                   skm.is_set(SKMF_ENHANCED) ? "enhanced"
                                             : "reduced";
    case SKM_LEVEL_NORMAL:   return "base";
    case SKM_VIEW_TRAINING:  return "training";
    case SKM_VIEW_TARGETS:   return "targets";
    case SKM_VIEW_PROGRESS:  return "progress";
    case SKM_VIEW_POINTS:    return "points";
    case SKM_VIEW_NEW_LEVEL: return "new level";
    case SKM_VIEW_COST:      return "cost";
    default: die ("Invalid switch state.");
    }
}

void SkillMenuSwitch::set_state(skill_menu_state state)
{
    // We only set it if it's a valid state.
    for (auto candidate : m_states)
    {
        if (candidate == state)
        {
            m_state = state;
            return;
        }
    }
}

int SkillMenuSwitch::size() const
{
    if (m_states.size() <= 1)
        return 0;
    else
        return formatted_string::parse_string(m_text).width();
}

bool SkillMenuSwitch::toggle()
{
    if (m_states.size() <= 1)
        return false;

    auto it = find(begin(m_states), end(m_states), m_state);
    ASSERT(it != m_states.end());
    ++it;
    if (it == m_states.end())
        it = m_states.begin();

    m_state = *it;
    update();
    return true;
}

void SkillMenuSwitch::update()
{
    if (m_states.size() <= 1)
    {
        set_text("");
        return;
    }

    const vector<int> hotkeys = get_hotkeys();
    ASSERT(hotkeys.size());
    string text = make_stringf(" [<yellow>%c</yellow>] ", hotkeys[0]);
    for (auto it = m_states.begin(); it != m_states.end(); ++it)
    {
        if (it != m_states.begin())
            text += '|';

        const string col = (*it == m_state) ? "white" : "darkgrey";
        text += make_stringf("<%s>%s</%s>", col.c_str(), get_name(*it).c_str(),
                             col.c_str());
    }
    if (m_name.empty())
        text += "  ";
    else
        text += make_stringf(" %s  ", m_name.c_str());
    set_text(text);
}

#define TILES_COL 6
SkillMenu::SkillMenu() : PrecisionMenu(), m_min_coord(), m_max_coord(),
                         m_help_button(nullptr)
{
}

void SkillMenu::init_experience()
{
    if (is_set(SKMF_EXPERIENCE) && !m_skill_backup.state_saved())
    {
        m_skill_backup.save();
        if (you.auto_training)
            for (int i = 0; i < NUM_SKILLS; ++i)
            {
                // only enable currently autotraining skills, not all skills
                const skill_type sk = skill_type(i);
                if (!you.training[sk])
                    you.train[sk] = TRAINING_DISABLED;
            }
        you.auto_training = false;
        reset_training();
        you.clear_training_targets();

        for (int i = 0; i < NUM_SKILLS; ++i)
        {
            const skill_type sk = skill_type(i);
            if (!is_useless_skill(sk) && !you.can_currently_train[sk])
            {
                you.can_currently_train.set(sk);
                you.train[sk] = TRAINING_DISABLED;
            }
        }
    }
}

/**
 * resolve the player's experience state at the end of the skill menu, dealing
 * with any experience applied to this skill menu instance (e.g. by a potion
 * of experience).
 *
 * @param experience_change whether to actually do the experience change, or
 *                          just do cleanup.
 */
void SkillMenu::finish_experience(bool experience_change)
{
    if (is_set(SKMF_EXPERIENCE) && m_skill_backup.state_saved())
    {
        if (experience_change)
        {
            redraw_screen();
            update_screen();
            unwind_bool change_xp_for_real(crawl_state.simulating_xp_gain, false);
            train_skills();
        }
        m_skill_backup.restore_training();
        m_skill_backup = skill_state();
    }
}

void SkillMenu::init(int flag, int region_height)
{
    m_flags = flag;
    init_flags();

    init_experience();

#ifdef USE_TILE_LOCAL
    const int char_height = tiles.get_crt_font()->char_height();
    if (Options.tile_menu_icons)
    {
        line_height = min((region_height - char_height * 6) / SK_ARR_LN,
                          Options.tile_cell_pixels);
        set_flag(SKMF_SKILL_ICONS);
    }
    else
        line_height = char_height;
#endif

    m_min_coord.x = 1;
    m_min_coord.y = 1;
    m_pos = m_min_coord;
    m_ff = new MenuFreeform();

    m_max_coord.x = MIN_COLS + 1;

#ifdef USE_TILE_LOCAL
    m_max_coord.y = region_height / char_height;
    if (is_set(SKMF_SKILL_ICONS))
    {
        m_ff->set_height(line_height);
        m_max_coord.x += 2 * TILES_COL;
    }
#else
    m_max_coord.y = region_height + 1;
#endif

    m_ff->init(m_min_coord, m_max_coord, "freeform");
    attach_object(m_ff);
    set_active_object(m_ff);

    if (is_set(SKMF_SPECIAL))
        init_title();

    m_pos.x++;
    const int col_split = MIN_COLS / 2
                          + (is_set(SKMF_SKILL_ICONS) ? TILES_COL : 0);
    for (int col = 0; col < SK_ARR_COL; ++col)
        for (int ln = 0; ln < SK_ARR_LN; ++ln)
        {
            m_skills[ln][col] = SkillMenuEntry(coord_def(m_pos.x
                                                         + col_split * col,
                                                         m_pos.y + ln));
        }

    m_pos.y += SK_ARR_LN;
#ifdef USE_TILE_LOCAL
    if (is_set(SKMF_SKILL_ICONS))
        m_pos.y = tiles.to_lines(m_pos.y, line_height);
    else
        ++m_pos.y;
#endif

    init_button_row();
    --m_pos.x;
    init_switches();

    if (m_pos.y < m_max_coord.y - 1)
        shift_bottom_down();

    if (is_set(SKMF_SPECIAL))
        set_title();
    set_skills();
    set_default_help();

    if (is_set(SKMF_EXPERIENCE))
        refresh_display();

    m_highlighter = new BoxMenuHighlighter(this);
    m_highlighter->init(coord_def(-1,-1), coord_def(-1,-1), "highlighter");
    attach_object(m_highlighter);

    m_ff->set_visible(true);
    m_highlighter->set_visible(true);
    refresh_button_row();
    do_skill_enabled_check();
}

static string _format_skill_target(int target)
{
    // Use locale-sensitive decimal marker for consistency with other parts of
    // this menu.
    std::lconv *locale_data = std::localeconv();
    return make_stringf("%d%s%d", target / 10,
                            locale_data->decimal_point, target % 10);
}

static keyfun_action _keyfun_target_input(int &ch)
{
    if (ch == '-')
        return KEYFUN_BREAK; // reset to 0
    // Use the locale decimal point, because atof (used in read_skill_target)
    // is locale-sensitive, as is the output of printf code.
    // `decimal_point` on the result is guaranteed to be non-empty by the
    // standard.
    std::lconv *locale_data = std::localeconv();

    if (ch == CONTROL('K') || ch == CONTROL('D') || ch == CONTROL('W') ||
            ch == CONTROL('U') || ch == CONTROL('A') || ch == CONTROL('E') ||
            ch == CK_ENTER || ch == CK_BKSP || ch == CK_ESCAPE ||
            ch < 0 || // this should get all other special keys
            ch == *locale_data->decimal_point || isadigit(ch))
    {
        return KEYFUN_PROCESS;
    }
    return KEYFUN_IGNORE;
}

int SkillMenu::read_skill_target(skill_type sk)
{
    SkillMenuEntry *entry = find_entry(sk);
    ASSERT(entry);
    EditableTextItem *progress = entry->get_progress();
    ASSERT(progress);

    const int old_target = you.get_training_target(sk);
    const string prefill = old_target <= 0 ? "0"
                                           : _format_skill_target(old_target);

    progress->set_editable(true, 5);
    progress->set_highlight_colour(RED);

    // for webtiles dialog input
    progress->set_prompt(make_stringf("Enter a skill target for %s: ",
                                            skill_name(sk)));
    progress->set_tag("skill_target");

    edit_result r = progress->edit(&prefill, _keyfun_target_input);

    const char *result_buf = r.text.c_str();

    int input;
    if (r.reader_result == '-')
        input = 0;
    else if (r.reader_result || result_buf[0] == '\0')
    {
        // editing canceled
        cancel_set_target();
        return -1;
    }
    else
    {
        input = round(atof(result_buf) * 10.0);    // TODO: parse fixed point?
        if (input > 270)
        {
            // 27.0 is the maximum target
            set_help("<lightred>Your training target must be 27 or below!</lightred>");
            return -1;
        }
        else
            set_help("");
    }
    you.set_training_target(sk, input);
    cancel_set_target();
    refresh_display();
    return input;
}

void SkillMenu::clear()
{
    PrecisionMenu::clear(); // deletes m_ff, which deletes its entries
    m_switches.clear();
    m_ff = nullptr;
    m_help_button = nullptr;
    m_middle_button = nullptr;
    m_clear_targets_button = nullptr;
    m_skill_backup = skill_state();
    m_flags = 0;
}

//Public methods
void SkillMenu::clear_flag(int flag)
{
    m_flags &= ~flag;
}

bool SkillMenu::is_set(int flag) const
{
    return m_flags & flag;
}

void SkillMenu::set_flag(int flag)
{
    m_flags |= flag;
}

void SkillMenu::toggle_flag(int flag)
{
    m_flags ^= flag;
}

void SkillMenu::add_item(TextItem* item, const int size, coord_def &coord)
{
    if (coord.x + size > m_max_coord.x)
    {
        coord.x = 1;
        ++coord.y;
    }
    item->set_bounds(coord, coord_def(coord.x + size, coord.y + 1));
    item->set_visible(true);
    m_ff->attach_item(item);
    if (size)
        coord.x += size + 1;
}

void SkillMenu::cancel_help()
{
    clear_flag(SKMF_HELP);
    refresh_names();
    set_default_help();
}

/**
 * Does the player have at least one skill enabled?
 * Side effect: will set an error message in the help line if not.
 *
 * @return true if the check passes: either a skill is enabled or no skills
 *         can be enabled.
 */
bool SkillMenu::do_skill_enabled_check()
{
    if (skills_being_trained())
        return true;

    if (trainable_skills())
    {
        // Shouldn't happen, but crash rather than locking the player in the
        // menu. Training will be fixed up on load.
        ASSERT(!you.has_mutation(MUT_DISTRIBUTED_TRAINING));
        set_help("<lightred>You need to enable at least one skill.</lightred>");
        // It can be confusing if the only trainable skills are hidden. Turn on
        // SKM_SHOW_ALL if so.
        if (get_state(SKM_SHOW) == SKM_SHOW_DEFAULT)
        {
            bool showing_trainable = false;
            for (skill_type sk = SK_FIRST_SKILL; sk < NUM_SKILLS; ++sk)
                if (_show_skill(sk, SKM_SHOW_DEFAULT) && can_enable_skill(sk))
                {
                    showing_trainable = true;
                    break;
                }
            if (!showing_trainable)
                toggle(SKM_SHOW);
        }
        return false;
    }
    return true;
}

bool SkillMenu::exit(bool just_reset)
{
    if (just_reset)
    {
        finish_experience(false);
        clear();
        return true;
    }
    if (crawl_state.seen_hups)
    {
        clear();
        return true;
    }

    // Before we exit, make sure there's at least one skill enabled.
    if (!do_skill_enabled_check())
        return false;

    finish_experience(true);

    clear();
    return true;
}

#ifdef USE_TILE_LOCAL
int SkillMenu::get_line_height()
{
    return line_height;
}
#endif

int SkillMenu::get_raw_skill_level(skill_type sk)
{
    return m_skill_backup.skills[sk];
}

int SkillMenu::get_saved_skill_level(skill_type sk, bool real)
{
    if (real)
        return m_skill_backup.real_skills[sk];
    else
        return m_skill_backup.changed_skills[sk];
}

skill_menu_state SkillMenu::get_state(skill_menu_switch sw)
{
    if (is_set(SKMF_EXPERIENCE))
    {
        switch (sw)
        {
        case SKM_MODE:  return SKM_MODE_MANUAL;
        case SKM_DO:    return SKM_DO_FOCUS;
        case SKM_VIEW:  return SKM_VIEW_NEW_LEVEL;
        default:        return !m_switches[sw] ? SKM_NONE
                                               : m_switches[sw]->get_state();
        }
    }
    else if (!m_switches[sw])
    {
        if (you.has_mutation(MUT_DISTRIBUTED_TRAINING))
        {
            switch (sw)
            {
            case SKM_MODE:  return SKM_MODE_MANUAL;
            case SKM_DO:    return SKM_DO_FOCUS;
            case SKM_SHOW:  return SKM_SHOW_ALL;
            default:        return SKM_NONE;
            }
        }
        else
            return SKM_NONE;
    }
    else
        return m_switches[sw]->get_state();
}

void SkillMenu::set_target_mode()
{
    if (get_state(SKM_VIEW) != SKM_VIEW_TARGETS && m_switches[SKM_VIEW])
    {
        m_switches[SKM_VIEW]->set_state(SKM_VIEW_TARGETS);
        m_switches[SKM_VIEW]->update();
        refresh_display();
    }
    set_flag(SKMF_SET_TARGET);
    refresh_names();
}

void SkillMenu::cancel_set_target()
{
    clear_flag(SKMF_SET_TARGET);
    refresh_names();
}

void SkillMenu::clear_targets()
{
    if (get_state(SKM_VIEW) != SKM_VIEW_TARGETS)
        return;
    you.clear_training_targets();
    refresh_display();
}

void SkillMenu::help()
{
    if (!is_set(SKMF_HELP))
    {
        string text;
        if (is_set(SKMF_SIMPLE))
            text = hints_skills_description_info();
        else
            text = "Press the letter of a skill to read its description.\n"
                   "Press <w>?</w> for a general explanation"
                   " of skilling and the various toggles.";
        set_help(text);
    }
    else
    {
        if (!is_set(SKMF_SIMPLE))
            show_skill_menu_help();
        set_default_help();
    }
    toggle_flag(SKMF_HELP);
    refresh_names();
}

void SkillMenu::select(skill_type sk, int keyn)
{
    if (is_set(SKMF_HELP))
        show_description(sk);
    else if (skm.get_state(SKM_VIEW) == SKM_VIEW_TARGETS
                                            && skm.is_set(SKMF_SET_TARGET))
    {
        read_skill_target(sk);
    }
    else if (get_state(SKM_DO) == SKM_DO_PRACTISE
             || get_state(SKM_DO) == SKM_DO_FOCUS)
    {
        toggle_practise(sk, keyn);
        if (get_state(SKM_VIEW) == SKM_VIEW_TRAINING || is_set(SKMF_EXPERIENCE)
            || keyn >= 'A' && keyn <= 'Z')
        {
            refresh_display();
        }
    }
}

void SkillMenu::toggle(skill_menu_switch sw)
{
    if (!m_switches[sw]->toggle())
        return;

    // XXX: should use a pointer instead.
    FixedVector<training_status, NUM_SKILLS> tmp;

    switch (sw)
    {
    case SKM_MODE:
        you.auto_training = !you.auto_training;
        // TODO: these are probably now redundant
        Options.default_manual_training = !you.auto_training;
        Options.prefs_dirty = true;

        // Switch the skill train state with the saved version.
        tmp = you.train;
        you.train = you.train_alt;
        you.train_alt = tmp;

        reset_training();
        break;
    case SKM_DO:
        you.skill_menu_do = get_state(SKM_DO);
        refresh_names();
        if (m_ff->get_active_item() != nullptr
            && !m_ff->get_active_item()->can_be_highlighted())
        {
            m_ff->activate_default_item();
        }
        break;
    case SKM_SHOW:
        set_skills();
        break;
    case SKM_VIEW:
        you.skill_menu_view = get_state(SKM_VIEW);
        break;
    case SKM_LEVEL: break;
    }
    refresh_display();
    set_help(m_switches[sw]->get_help());
}

// Private methods
SkillMenuEntry* SkillMenu::find_entry(skill_type sk)
{
    for (int col = 0; col < SK_ARR_COL; ++col)
        for (int ln = 0; ln < SK_ARR_LN; ++ln)
            if (m_skills[ln][col].get_skill() == sk)
                return &m_skills[ln][col];

    return nullptr;
}

void SkillMenu::init_flags()
{
    if (crawl_state.game_is_hints_tutorial())
        set_flag(SKMF_SIMPLE);
    else
        set_flag(SKMF_APTITUDE);

    for (unsigned int i = 0; i < NUM_SKILLS; ++i)
    {
        skill_type type = skill_type(i);
        if (you.skill(type, 10) > you.skill(type, 10, true))
            set_flag(SKMF_ENHANCED);
        else if (you.skill(type, 10) < you.skill(type, 10, true))
            set_flag(SKMF_REDUCED);
    }
}

void SkillMenu::init_title()
{
    m_title = new NoSelectTextItem();
    m_title->set_bounds(m_pos,
                        coord_def(m_max_coord.x, m_pos.y + 1));
    ++m_pos.y;
    m_title->set_fg_colour(WHITE);
    m_ff->attach_item(m_title);
    m_title->set_visible(true);
}

void SkillMenu::init_button_row()
{
    m_help = new FormattedTextItem();
    int help_height = 3;
    if (is_set(SKMF_SIMPLE))
    {
        // We just assume that the player won't learn too many skills while
        // in tutorial/hint mode.
        m_pos.y -= 1;
        help_height += 2;
    }

    m_help->set_bounds(m_pos, coord_def(m_max_coord.x, m_pos.y + help_height));
    m_pos.y += help_height;
    m_ff->attach_item(m_help);
    m_help->set_fg_colour(LIGHTGREY);
    m_help->set_visible(true);

    if (!is_set(SKMF_SPECIAL))
    {
        // left button always display help.
        m_help_button = new FormattedTextItem();
        m_help_button->set_id(SKM_HELP);
        m_help_button->add_hotkey('?');
        m_help_button->set_highlight_colour(YELLOW);
        add_item(m_help_button, 23, m_pos);

        // middle button is used to display [a-z] legends, and also to set a
        // skill target in the proper mode.
        m_middle_button = new FormattedTextItem();
        m_middle_button->add_hotkey('=');
        m_middle_button->set_id(SKM_SET_TARGET);
        m_middle_button->set_highlight_colour(YELLOW);
        add_item(m_middle_button, 24, m_pos);

        // right button is either blank or shows target clearing options.
        m_clear_targets_button = new FormattedTextItem();
        m_clear_targets_button->set_id(SKM_CLEAR_TARGETS);
        m_clear_targets_button->add_hotkey('-');
        m_clear_targets_button->set_highlight_colour(YELLOW);
        add_item(m_clear_targets_button, 25, m_pos);
        refresh_button_row();
    }
}

void SkillMenu::init_switches()
{
    SkillMenuSwitch* sw;
    if (!you.has_mutation(MUT_DISTRIBUTED_TRAINING))
    {
        sw = new SkillMenuSwitch(zh_ui_active() ? "模式" : "mode", '/');
        m_switches[SKM_MODE] = sw;
        sw->add(SKM_MODE_AUTO);
        if (!is_set(SKMF_SPECIAL) && !is_set(SKMF_SIMPLE))
            sw->add(SKM_MODE_MANUAL);
        if (!you.auto_training)
            sw->set_state(SKM_MODE_MANUAL);
        sw->update();
        sw->set_id(SKM_MODE);
        add_item(sw, sw->size(), m_pos);

        sw = new SkillMenuSwitch(zh_ui_active() ? "模式" : "skill", '|');
        m_switches[SKM_DO] = sw;
        if (!is_set(SKMF_EXPERIENCE)
            && (is_set(SKMF_SIMPLE) || Options.skill_focus != SKM_FOCUS_ON))
        {
            sw->add(SKM_DO_PRACTISE);
        }
        if (!is_set(SKMF_SIMPLE) && Options.skill_focus != SKM_FOCUS_OFF)
            sw->add(SKM_DO_FOCUS);

        sw->set_state(you.skill_menu_do);
        sw->add_hotkey('\t');
        sw->update();
        sw->set_id(SKM_DO);
        add_item(sw, sw->size(), m_pos);

        sw = new SkillMenuSwitch(zh_ui_active() ? "技能" : "skills", '*');
        m_switches[SKM_SHOW] = sw;
        sw->add(SKM_SHOW_DEFAULT);
        if (!is_set(SKMF_SIMPLE))
        {
            sw->add(SKM_SHOW_ALL);
            if (Options.default_show_all_skills)
                sw->set_state(SKM_SHOW_ALL);
        }
        sw->update();
        sw->set_id(SKM_SHOW);
        add_item(sw, sw->size(), m_pos);
    }

    if (is_set(SKMF_CHANGED))
    {
        sw = new SkillMenuSwitch(zh_ui_active() ? "等级" : "level", '_');
        m_switches[SKM_LEVEL] = sw;
        sw->add(SKM_LEVEL_ENHANCED);
        sw->add(SKM_LEVEL_NORMAL);
        sw->update();
        sw->set_id(SKM_LEVEL);
        add_item(sw, sw->size(), m_pos);
    }

    sw = new SkillMenuSwitch("", '!');
    m_switches[SKM_VIEW] = sw;
    if (!is_set(SKMF_SPECIAL) || you.wizard)
    {
        sw->add(SKM_VIEW_TRAINING);

        sw->add(SKM_VIEW_COST);

        if (!you.auto_training)
            sw->set_state(SKM_VIEW_COST);

        if (!you.has_mutation(MUT_DISTRIBUTED_TRAINING))
            sw->add(SKM_VIEW_TARGETS);
    }

    if (you.wizard)
    {
        sw->add(SKM_VIEW_PROGRESS);
        sw->add(SKM_VIEW_POINTS);
    }

    if (is_set(SKMF_SPECIAL))
    {
        sw->add(SKM_VIEW_NEW_LEVEL);
        sw->set_state(SKM_VIEW_NEW_LEVEL);
    }
    else
        sw->set_state(you.skill_menu_view);

    sw->update();
    sw->set_id(SKM_VIEW);
    add_item(sw, sw->size(), m_pos);
}

void SkillMenu::refresh_display()
{
    if (is_set(SKMF_EXPERIENCE))
        train_skills(true);

    for (int ln = 0; ln < SK_ARR_LN; ++ln)
        for (int col = 0; col < SK_ARR_COL; ++col)
            m_skills[ln][col].refresh(true);

    if (is_set(SKMF_EXPERIENCE))
        m_skill_backup.restore_levels();
    refresh_button_row();
}

void SkillMenu::refresh_button_row()
{
    if (is_set(SKMF_SPECIAL))
        return;
    const string helpstring = "[<yellow>?</yellow>] ";
    const string azstring = "[<yellow>a</yellow>-<yellow>z</yellow>] ";

    string legend = is_set(SKMF_SIMPLE)
        ? (zh_ui_active() ? "技能说明" : "Skill descriptions")
        : (zh_ui_active() ? "帮助" : "Help");
    string midlegend = "";
    string clearlegend = "";
    if (is_set(SKMF_HELP))
    {
        legend = is_set(SKMF_SIMPLE) ? (zh_ui_active() ? "返回技能选择" : "Return to skill selection")
                 : (zh_ui_active() ? "<w>帮助</w>" : "<w>Help</w>");
        midlegend = azstring + (zh_ui_active() ? "查看技能详情" : "skill descriptions");
    }
    else if (!is_set(SKMF_SIMPLE) && get_state(SKM_VIEW) == SKM_VIEW_TARGETS)
    {
        if (is_set(SKMF_SET_TARGET))
        {
            midlegend = azstring + (zh_ui_active() ? "设定技能目标" : "set skill target");
            clearlegend = zh_ui_active() ? "[<yellow>-</yellow>] 清除选中目标" : "[<yellow>-</yellow>] clear selected target";
        }
        else
        {
            midlegend = zh_ui_active() ? "[<yellow>=</yellow>] 设定技能目标" : "[<yellow>=</yellow>] set a skill target";
            clearlegend = zh_ui_active() ? "[<yellow>-</yellow>] 清除全部目标" : "[<yellow>-</yellow>] clear all targets";
        }
    }
    else if (!you.has_mutation(MUT_DISTRIBUTED_TRAINING)) // SKM_VIEW_TARGETS unavailable for Gn
        midlegend = zh_ui_active() ? "[<yellow>=</yellow>] 设定技能目标" : "[<yellow>=</yellow>] set a skill target";

    m_help_button->set_text(helpstring + legend);
    m_middle_button->set_text(midlegend);
    m_clear_targets_button->set_text(clearlegend + "\n");
}

void SkillMenu::refresh_names()
{
    SkillMenuEntry::m_letter = '9';
    bool default_set = false;
    for (int col = 0; col < SK_ARR_COL; ++col)
        for (int ln = 0; ln < SK_ARR_LN; ++ln)
        {
            SkillMenuEntry& skme = m_skills[ln][col];
            if (!default_set && skme.is_selectable())
            {
                m_ff->set_default_item(skme.get_name_item());
                default_set = true;
            }
            skme.set_name(false);
        }
    set_links();
    if (m_ff->get_active_item() != nullptr
        && !m_ff->get_active_item()->can_be_highlighted())
    {
        m_ff->activate_default_item();
    }
    refresh_button_row();
}

void SkillMenu::set_default_help()
{
    string text;
    if (is_set(SKMF_EXPERIENCE))
    {
        text = zh_ui_active()
            ? "选择你希望注入经验的技能；选中技能将提升至<cyan>青色</cyan>所示等级。"
            : "Select the skills you want to be trained. "
               "The chosen skills will be raised to the level shown in "
               "<cyan>cyan</cyan>.";
    }
    else if (is_set(SKMF_SIMPLE))
        text = hints_skills_info();
    else
    {
        if (!is_set(SKMF_MANUAL))
            text = m_switches[SKM_VIEW]->get_help();

        if (get_state(SKM_LEVEL) == SKM_LEVEL_ENHANCED)
            text += m_switches[SKM_LEVEL]->get_help() + " ";
        else
            text += zh_ui_active()
                ? "种族资质以<white>白色</white>显示。"
                : "The species aptitude is in <white>white</white>. ";

        if (is_set(SKMF_MANUAL))
            text += zh_ui_active()
                ? "技能手册加成以<lightred>红色</lightred>显示。"
                : "Bonus from skill manuals is in <lightred>red</lightred>. ";
    }

    m_help->set_text(text);
}

void SkillMenu::set_help(string msg)
{
    if (msg.empty())
        set_default_help();
    else
        m_help->set_text(msg);
}

void SkillMenu::set_skills()
{
    int previous_active;
    if (m_ff->get_active_item() != nullptr)
        previous_active = m_ff->get_active_item()->get_id();
    else
        previous_active = -1;

    SkillMenuEntry::m_letter = '9';
    bool default_set = false;
    clear_flag(SKMF_MANUAL);

    int col = 0, ln = 0;

    for (int i = 0; i < ndisplayed_skills; ++i)
    {
        skill_type sk = skill_display_order[i];
        SkillMenuEntry& skme = m_skills[ln][col];

        if (sk == SK_COLUMN_BREAK)
        {
            while (ln < SK_ARR_LN)
            {
                m_skills[ln][col].set_skill();
                ln++;
            }
            col++;
            ln = 0;
            continue;
        }
        else if (!is_invalid_skill(sk) && !_show_skill(sk, get_state(SKM_SHOW)))
            continue;
        else
        {
            skme.set_skill(sk);
            if (!default_set && skme.is_selectable())
            {
                m_ff->set_default_item(skme.get_name_item());
                default_set = true;
            }
        }
        ++ln;
    }
    if (previous_active != -1)
        m_ff->set_active_item(previous_active);

    set_links();
}

void SkillMenu::toggle_practise(skill_type sk, int keyn)
{
    ASSERT(you.can_currently_train[sk]);
    if (keyn >= 'A' && keyn <= 'Z')
        you.train.init(TRAINING_DISABLED);
    if (get_state(SKM_DO) == SKM_DO_PRACTISE)
        set_training_status(sk, you.train[sk] ? TRAINING_DISABLED : TRAINING_ENABLED);
    else if (get_state(SKM_DO) == SKM_DO_FOCUS)
        set_training_status(sk, (training_status)((you.train[sk] + 1) % NUM_TRAINING_STATUSES));
    else
        die("Invalid state.");
    reset_training();
    if (is_magic_skill(sk) && you.has_mutation(MUT_INNATE_CASTER))
    {
        // This toggles every single magic skill, so let's just regenerate the display.
        refresh_display();
        return;
    }

    // Otherwise, only toggle the affected skill button.
    SkillMenuEntry* skme = find_entry(sk);
    skme->set_name(true);
    const vector<int> hotkeys = skme->get_name_item()->get_hotkeys();

    if (!hotkeys.empty())
    {
        int letter;
        letter = hotkeys[0];
        ASSERT(letter != '9'); // if you get here, make the skill menu smaller
        if (letter == 'z')
            letter = '0';
        else
            ++letter;

        MenuItem* next_item = m_ff->find_item_by_hotkey(letter);
        if (next_item != nullptr)
        {
            if (m_ff->get_active_item() != nullptr && keyn == CK_ENTER)
                m_ff->set_active_item(next_item);
            else
                m_ff->set_default_item(next_item);
        }
    }
}

void SkillMenu::set_title()
{
    string t;
    if (is_set(SKMF_EXPERIENCE))
    {
        t = "You have gained great experience. "
            "Select the skills to train.";
    }

    m_title->set_text(t);
}

void SkillMenu::shift_bottom_down()
{
    const coord_def down(0, 1);
    m_help->move(down);
    for (auto &entry : m_switches)
        entry.second->move(down);

    if (m_help_button)
    {
        m_help_button->move(down);
        m_middle_button->move(down);
        m_clear_targets_button->move(down);
    }
}

void SkillMenu::show_description(skill_type sk)
{
    describe_skill(sk);
}

TextItem* SkillMenu::find_closest_selectable(int start_ln, int col)
{
    int delta = 0;
    while (1)
    {
        int ln_up = max(0, start_ln - delta);
        int ln_down = min(SK_ARR_LN, start_ln + delta);
        if (m_skills[ln_up][col].is_selectable())
            return m_skills[ln_up][col].get_name_item();
        else if (m_skills[ln_down][col].is_selectable())
            return m_skills[ln_down][col].get_name_item();
        else if (ln_up == 0 && ln_down == SK_ARR_LN)
            return nullptr;

        ++delta;
    }
}

void SkillMenu::set_links()
{
    TextItem* top_left = nullptr;
    TextItem* top_right = nullptr;
    TextItem* bottom_left = nullptr;
    TextItem* bottom_right = nullptr;

    for (int ln = 0; ln < SK_ARR_LN; ++ln)
    {
        if (m_skills[ln][0].is_selectable())
        {
            TextItem* left = m_skills[ln][0].get_name_item();
            left->set_link_up(nullptr);
            left->set_link_down(nullptr);
            left->set_link_right(find_closest_selectable(ln, 1));
            if (top_left == nullptr)
                top_left = left;
            bottom_left = left;
        }
        if (m_skills[ln][1].is_selectable())
        {
            TextItem* right = m_skills[ln][1].get_name_item();
            right->set_link_up(nullptr);
            right->set_link_down(nullptr);
            right->set_link_left(find_closest_selectable(ln, 0));
            if (top_right == nullptr)
                top_right = right;
            bottom_right = right;
        }
    }
    if (top_left != nullptr)
    {
        top_left->set_link_up(bottom_right);
        bottom_left->set_link_down(top_right);
    }
    if (top_right != nullptr)
    {
        top_right->set_link_up(bottom_left);
        bottom_right->set_link_down(top_left);
    }
}

class UISkillMenu : public Widget
{
public:
    UISkillMenu(int _flag) : flag(_flag) {};
    ~UISkillMenu() {};

    virtual void _render() override;
    virtual SizeReq _get_preferred_size(Direction dim, int prosp_width) override;
    virtual void _allocate_region() override;
#ifdef USE_TILE_LOCAL
    virtual bool on_event(const Event& ev) override;
#endif

protected:
    int flag;
};

SizeReq UISkillMenu::_get_preferred_size(Direction dim, int /*prosp_width*/)
{
#ifdef USE_TILE_LOCAL
    SizeReq ret;
    if (!dim)
        ret = { 90, 90 };
    else
        ret = { 25, 38 };

    const FontWrapper* font = tiles.get_crt_font();
    const int f = !dim ? font->char_width() : font->char_height();
    ret.min *= f;
    ret.nat *= f;

    return ret;
#else
    if (!dim)
        return { 80, 80 };
    else
        return { 24, 24 };
#endif
}

void UISkillMenu::_allocate_region()
{
    skm.exit(true);
    skm.init(flag, m_region.height);
}

void UISkillMenu::_render()
{
#ifdef USE_TILE_LOCAL
    GLW_3VF t = {(float)m_region.x, (float)m_region.y, 0}, s = {1, 1, 1};
    glmanager->set_transform(t, s);
#endif
    skm.draw_menu();
#ifdef USE_TILE_LOCAL
    glmanager->reset_transform();
#endif
}

#ifdef USE_TILE_LOCAL
bool UISkillMenu::on_event(const Event& ev)
{
    if (ev.type() != Event::Type::MouseMove
     && ev.type() != Event::Type::MouseDown
     && ev.type() != Event::Type::MouseWheel)
    {
        return Widget::on_event(ev);
    }

    const auto mouse_event = static_cast<const MouseEvent&>(ev);

    wm_mouse_event mev = ui::to_wm_event(mouse_event);
    mev.px -= m_region.x;
    mev.py -= m_region.y;

    int key = skm.handle_mouse(mev);
    if (key && key != CK_NO_KEY)
    {
        wm_keyboard_event fake_key = {0};
        fake_key.keysym.sym = key;
        KeyEvent key_ev(Event::Type::KeyDown, fake_key);
        Widget::on_event(key_ev);
    }

    if (ev.type() == Event::Type::MouseMove)
        _expose();

    return true;
}
#endif

#ifdef USE_TILE_LOCAL
static void _prompt_skill_target_card(skill_type sk)
{
    const string sk_zh = zh_ui_active() ? zh_translate_text(skill_name(sk)) : skill_name(sk);
    const int cur_target = you.get_training_target(sk);
    string input_buf = cur_target > 0 ? _format_skill_target(cur_target) : "";
    bool done = false;

    auto vbox = make_shared<Box>(Widget::VERT);
    vbox->set_cross_alignment(Widget::STRETCH);

    auto title_txt = make_shared<Text>();
    title_txt->set_font(tiles.get_title_font());
    title_txt->set_wrap_text(true);
    title_txt->set_text(formatted_string::parse_string(make_stringf(
        "<yellow>%s · %s</yellow>",
        zh_ui_active() ? "设定修炼目标" : "Set Skill Target",
        sk_zh.c_str())));

    auto status_txt = make_shared<Text>();
    status_txt->set_wrap_text(true);
    auto update_status = [&](const string &warn = "") {
        string disp = input_buf.empty()
            ? (zh_ui_active() ? "无目标 (0)" : "None (0)")
            : input_buf;
        string s = make_stringf("%s<white>%s</white>",
            zh_ui_active() ? "目标等级（上限 27.0）：" : "Target level (max 27.0): ",
            disp.c_str());
        if (!warn.empty())
            s += "\n<lightred>" + warn + "</lightred>";
        status_txt->set_text(formatted_string::parse_string(s));
    };
    update_status();

    auto hdr_box = make_shared<Box>(Widget::VERT);
    hdr_box->set_cross_alignment(Widget::STRETCH);
    hdr_box->add_child(title_txt);
    status_txt->set_margin_for_sdl(6, 0, 0, 0);
    hdr_box->add_child(status_txt);

    auto hdr_card = make_shared<GlassPanel>(hdr_box, 14, 12, true, 12.0f);
    hdr_card->set_margin_for_sdl(0, 0, 12, 0);
    vbox->add_child(hdr_card);

    auto preset_grid = make_shared<Grid>();
    preset_grid->stretch_h = true;
    const int presets[] = { 0, 50, 80, 120, 160, 200, 270 };
    const char *preset_labels[] = { "清除(0)", "5.0", "8.0", "12.0", "16.0", "20.0", "27.0" };
    for (int i = 0; i < 7; ++i)
    {
        auto btn = make_shared<MenuButton>();
        btn->card_style = MenuButton::CardStyle::SubtlePill;
        auto lbl = make_shared<Text>(formatted_string(preset_labels[i],
            presets[i] == 0 ? LIGHTRED : YELLOW));
        lbl->set_margin_for_sdl(8, 10);
        auto cx = make_shared<Box>(Widget::HORZ);
        cx->set_main_alignment(Widget::CENTER);
        cx->add_child(lbl);
        btn->set_child(cx);
        const int target_val = presets[i];
        btn->on_activate_event([&, target_val](const ActivateEvent&) {
            you.set_training_target(sk, target_val);
            done = true;
            return true;
        });
        preset_grid->add_child(btn, i % 4, i / 4);
    }
    auto cancel_btn = make_shared<MenuButton>();
    cancel_btn->card_style = MenuButton::CardStyle::SubtlePill;
    auto cancel_lbl = make_shared<Text>(formatted_string(
        zh_ui_active() ? "取消" : "Cancel", LIGHTGREY));
    cancel_lbl->set_margin_for_sdl(8, 10);
    auto cancel_cx = make_shared<Box>(Widget::HORZ);
    cancel_cx->set_main_alignment(Widget::CENTER);
    cancel_cx->add_child(cancel_lbl);
    cancel_btn->set_child(cancel_cx);
    cancel_btn->on_activate_event([&](const ActivateEvent&) {
        done = true;
        return true;
    });
    preset_grid->add_child(cancel_btn, 3, 1);

    vbox->add_child(preset_grid);

    auto popup = make_shared<ui::Popup>(vbox);
    popup->set_expand_width(true);
    popup->on_keydown_event([&](const KeyEvent &ev) {
        const int k = numpad_to_regular(ev.key(), true);
        if (k == CK_ESCAPE)
        {
            done = true;
            return true;
        }
        if (k == '-')
        {
            you.set_training_target(sk, 0);
            done = true;
            return true;
        }
        if (k == CK_ENTER)
        {
            if (input_buf.empty())
            {
                done = true;
                return true;
            }
            const int val = static_cast<int>(round(atof(input_buf.c_str()) * 10.0));
            if (val > 270)
            {
                update_status(zh_ui_active() ? "修炼目标不能超过 27.0！" : "Target must be 27 or below!");
                return true;
            }
            you.set_training_target(sk, max(0, val));
            done = true;
            return true;
        }
        if (k == CK_BKSP)
        {
            if (!input_buf.empty())
                input_buf.pop_back();
            update_status();
            return true;
        }
        if ((k >= '0' && k <= '9') || k == '.')
        {
            if (input_buf.size() < 5)
                input_buf.push_back(static_cast<char>(k));
            update_status();
            return true;
        }
        return true;
    });

    ui::run_layout(std::move(popup), done);
}

static void _run_skill_card_menu(int flag)
{
    const bool is_exp = (flag & SKMF_EXPERIENCE) != 0;
    const bool is_simple = crawl_state.game_is_hints_tutorial();
    const bool dist_train = you.has_mutation(MUT_DISTRIBUTED_TRAINING);

    skill_state exp_backup;
    if (is_exp)
    {
        exp_backup.save();
        if (you.auto_training)
            for (int i = 0; i < NUM_SKILLS; ++i)
            {
                const skill_type sk = skill_type(i);
                if (!you.training[sk])
                    you.train[sk] = TRAINING_DISABLED;
            }
        you.auto_training = false;
        reset_training();
        you.clear_training_targets();
        for (int i = 0; i < NUM_SKILLS; ++i)
        {
            const skill_type sk = skill_type(i);
            if (!is_useless_skill(sk) && !you.can_currently_train[sk])
            {
                you.can_currently_train.set(sk);
                you.train[sk] = TRAINING_DISABLED;
            }
        }
        if (clua.callbooleanfn(false, "auto_experience", nullptr))
        {
            redraw_screen();
            update_screen();
            unwind_bool change_xp_for_real(crawl_state.simulating_xp_gain, false);
            train_skills();
            exp_backup.restore_training();
            return;
        }
    }

    auto finish_exp = [&](bool apply) {
        if (is_exp && exp_backup.state_saved())
        {
            if (apply)
            {
                redraw_screen();
                update_screen();
                unwind_bool change_xp_for_real(crawl_state.simulating_xp_gain, false);
                train_skills();
            }
            exp_backup.restore_training();
            exp_backup = skill_state();
        }
    };

    bool show_all = dist_train || (!is_simple && Options.default_show_all_skills);
    bool help_mode = false;
    bool target_mode = false;
    bool enhanced_level = true;
    bool any_changed = false;
    for (int i = 0; i < NUM_SKILLS; ++i)
    {
        const skill_type sk = skill_type(i);
        if (you.skill(sk, 10) != you.skill(sk, 10, true))
        {
            any_changed = true;
            break;
        }
    }

    skill_menu_state do_mode = SKM_DO_FOCUS;
    if (is_exp || dist_train)
        do_mode = SKM_DO_FOCUS;
    else if (is_simple || Options.skill_focus == SKM_FOCUS_OFF)
        do_mode = SKM_DO_PRACTISE;
    else if (Options.skill_focus == SKM_FOCUS_ON)
        do_mode = SKM_DO_FOCUS;
    else
        do_mode = (you.skill_menu_do == SKM_DO_PRACTISE) ? SKM_DO_PRACTISE : SKM_DO_FOCUS;

    skill_menu_state view_mode = is_exp ? SKM_VIEW_NEW_LEVEL : you.skill_menu_view;
    if (!is_exp
        && view_mode != SKM_VIEW_TRAINING
        && view_mode != SKM_VIEW_COST
        && view_mode != SKM_VIEW_TARGETS)
    {
        view_mode = you.auto_training ? SKM_VIEW_TRAINING : SKM_VIEW_COST;
    }
    if (!is_exp && dist_train && view_mode == SKM_VIEW_TARGETS)
        view_mode = SKM_VIEW_TRAINING;

    const bool is_narrow = !wm || (wm->screen_height() > wm->screen_width())
        || (wm->screen_width() < 860);
    const int num_cols = is_narrow ? 1 : 2;

    auto vbox = make_shared<Box>(Widget::VERT);
    vbox->set_cross_alignment(Widget::STRETCH);

    // Header Obsidian-Gold Glass Card
    auto title_txt = make_shared<Text>();
    title_txt->set_font(tiles.get_title_font());
    title_txt->set_wrap_text(true);
    title_txt->set_text(formatted_string::parse_string(
        is_exp
            ? (zh_ui_active() ? "<yellow>◆ 经验分配 · 选择待提升技能</yellow>" : "<yellow>Experience Allocation</yellow>")
            : (zh_ui_active() ? "<yellow>◆ 技能修炼与经验分配</yellow>" : "<yellow>Skills & Experience</yellow>")));

    auto subtitle_txt = make_shared<Text>();
    subtitle_txt->set_wrap_text(true);
    subtitle_txt->set_margin_for_sdl(4, 0, 0, 0);

    auto hdr_box = make_shared<Box>(Widget::VERT);
    hdr_box->set_cross_alignment(Widget::STRETCH);
    hdr_box->add_child(title_txt);
    hdr_box->add_child(subtitle_txt);

    auto hdr_card = make_shared<GlassPanel>(hdr_box, 14, 10, true, 12.0f);
    hdr_card->set_margin_for_sdl(0, 0, 8, 0);
    vbox->add_child(hdr_card);

    auto scroller = make_shared<Scroller>();
    scroller->expand_h = true;
    scroller->expand_v = true;
    scroller->set_margin_for_sdl(0, 0, 8, 0);
    vbox->add_child(scroller);

    // Control bar buttons
    auto ctrl_grid = make_shared<Grid>();
    ctrl_grid->stretch_h = true;

    struct CtrlBtn {
        shared_ptr<MenuButton> btn;
        shared_ptr<Text> lbl;
    };
    auto make_ctrl = [&](const string &text, colour_t col, MenuButton::CardStyle st) -> CtrlBtn {
        auto btn = make_shared<MenuButton>();
        btn->card_style = st;
        auto lbl = make_shared<Text>(formatted_string(text, col));
        lbl->set_margin_for_sdl(7, 8);
        auto cx = make_shared<Box>(Widget::HORZ);
        cx->set_main_alignment(Widget::CENTER);
        cx->add_child(lbl);
        btn->set_child(cx);
        return { btn, lbl };
    };

    auto btn_mode   = make_ctrl("", LIGHTGREY, MenuButton::CardStyle::SubtlePill);
    auto btn_show   = make_ctrl("", LIGHTGREY, MenuButton::CardStyle::SubtlePill);
    auto btn_view   = make_ctrl("", LIGHTGREY, MenuButton::CardStyle::SubtlePill);
    auto btn_do     = make_ctrl("", LIGHTGREY, MenuButton::CardStyle::SubtlePill);
    auto btn_help   = make_ctrl("", LIGHTGREY, MenuButton::CardStyle::SubtlePill);
    auto btn_done   = make_ctrl(
        is_exp ? (zh_ui_active() ? "★ 确认分配" : "Confirm")
               : (zh_ui_active() ? "完成返回" : "Done"),
        is_exp ? WHITE : YELLOW,
        is_exp ? MenuButton::CardStyle::PrimaryGold : MenuButton::CardStyle::SubtlePill);

    if (is_narrow)
    {
        ctrl_grid->add_child(btn_mode.btn, 0, 0);
        ctrl_grid->add_child(btn_show.btn, 1, 0);
        ctrl_grid->add_child(btn_view.btn, 0, 1);
        ctrl_grid->add_child(btn_do.btn,   1, 1);
        ctrl_grid->add_child(btn_help.btn, 0, 2);
        ctrl_grid->add_child(btn_done.btn, 1, 2);
    }
    else
    {
        ctrl_grid->add_child(btn_mode.btn, 0, 0);
        ctrl_grid->add_child(btn_show.btn, 1, 0);
        ctrl_grid->add_child(btn_view.btn, 2, 0);
        ctrl_grid->add_child(btn_do.btn,   0, 1);
        ctrl_grid->add_child(btn_help.btn, 1, 1);
        ctrl_grid->add_child(btn_done.btn, 2, 1);
    }
    vbox->add_child(ctrl_grid);

    struct SkillCardRow {
        skill_type sk;
        int hotkey;
        shared_ptr<MenuButton> btn;
        shared_ptr<Image> icon;
        shared_ptr<Text> top_lbl;
        shared_ptr<Text> bot_lbl;
    };
    vector<SkillCardRow> rows;
    map<int, skill_type> hotkey_map;
    string custom_alert;
    bool done = false;

    auto skill_mastered = [&](skill_type sk) -> bool {
        return (is_exp ? exp_backup.skills[sk] : you.skills[sk]) >= MAX_SKILL_LEVEL;
    };

    auto skill_selectable = [&](skill_type sk) -> bool {
        if (is_invalid_skill(sk) || is_useless_skill(sk))
            return false;
        if (help_mode)
            return true;
        if (dist_train)
            return false;
        if (skill_mastered(sk))
            return false;
        return you.can_currently_train[sk];
    };

    auto update_header_and_ctrls = [&]() {
        if (!custom_alert.empty())
            subtitle_txt->set_text(formatted_string::parse_string(custom_alert));
        else if (help_mode)
            subtitle_txt->set_text(formatted_string::parse_string(
                zh_ui_active()
                    ? "<yellow>说明模式已开启：点击任意技能卡片查看详情，再点「技能说明」查看总览。</yellow>"
                    : "<yellow>Help mode: tap any skill to inspect it.</yellow>"));
        else if (target_mode)
            subtitle_txt->set_text(formatted_string::parse_string(
                zh_ui_active()
                    ? "<cyan>目标设定模式：点击任意技能卡片设定修炼目标等级（按 - 清空全部目标）。</cyan>"
                    : "<cyan>Target mode: tap any skill to set its target level.</cyan>"));
        else if (is_exp)
            subtitle_txt->set_text(formatted_string::parse_string(
                zh_ui_active()
                    ? "点击技能卡片选择注入经验，选中技能将升至<cyan>青色</cyan>预览等级。"
                    : "Select skills to train with experience."));
        else
            subtitle_txt->set_text(formatted_string::parse_string(
                zh_ui_active()
                    ? "点击卡片切换修炼状态（<darkgrey>关闭</darkgrey> / <white>修炼+</white> / <yellow>专注★</yellow>），种族资质为<white>白色</white>。"
                    : "Tap cards to toggle training (- / + / *)."));

        if (dist_train || is_exp || is_simple)
            btn_mode.lbl->set_text(formatted_string(zh_ui_active() ? "模式：固定" : "Mode: Fixed", DARKGREY));
        else
            btn_mode.lbl->set_text(formatted_string::parse_string(make_stringf(
                "%s<yellow>%s</yellow>",
                zh_ui_active() ? "模式：" : "Mode: ",
                you.auto_training ? (zh_ui_active() ? "自动" : "Auto")
                                  : (zh_ui_active() ? "手动" : "Manual"))));

        btn_show.lbl->set_text(formatted_string::parse_string(make_stringf(
            "%s<yellow>%s</yellow>",
            zh_ui_active() ? "列表：" : "Show: ",
            show_all ? (zh_ui_active() ? "全部技能" : "All")
                     : (zh_ui_active() ? "常用技能" : "Default"))));

        const char *view_label = "训练%";
        if (view_mode == SKM_VIEW_COST) view_label = zh_ui_active() ? "经验消耗" : "Cost";
        else if (view_mode == SKM_VIEW_TARGETS) view_label = zh_ui_active() ? "修炼目标" : "Targets";
        else if (view_mode == SKM_VIEW_NEW_LEVEL) view_label = zh_ui_active() ? "升级预览" : "New Lv";
        else view_label = zh_ui_active() ? "训练%" : "Train%";
        btn_view.lbl->set_text(formatted_string::parse_string(make_stringf(
            "%s<yellow>%s</yellow>", zh_ui_active() ? "视图：" : "View: ", view_label)));

        if (view_mode == SKM_VIEW_TARGETS && !is_exp && !dist_train)
        {
            btn_do.btn->card_style = target_mode ? MenuButton::CardStyle::AccentSave : MenuButton::CardStyle::SubtlePill;
            btn_do.lbl->set_text(formatted_string(
                target_mode ? (zh_ui_active() ? "正在设目标…" : "Setting…")
                            : (zh_ui_active() ? "设定目标" : "Set Target"),
                target_mode ? YELLOW : CYAN));
        }
        else
        {
            btn_do.btn->card_style = MenuButton::CardStyle::SubtlePill;
            btn_do.lbl->set_text(formatted_string::parse_string(make_stringf(
                "%s<yellow>%s</yellow>",
                zh_ui_active() ? "切换：" : "Toggle: ",
                do_mode == SKM_DO_FOCUS ? (zh_ui_active() ? "专注★" : "Focus")
                                        : (zh_ui_active() ? "开关+" : "Practise"))));
        }

        btn_help.btn->card_style = help_mode ? MenuButton::CardStyle::AccentSave : MenuButton::CardStyle::SubtlePill;
        btn_help.lbl->set_text(formatted_string(
            help_mode ? (zh_ui_active() ? "点卡片看详情" : "Tap for Help")
                      : (zh_ui_active() ? "技能说明" : "Help"),
            help_mode ? YELLOW : LIGHTGREY));
        btn_do.btn->_queue_allocation();
        btn_help.btn->_queue_allocation();
    };

    auto refresh_row_contents = [&]() {
        if (is_exp)
            train_skills(true);

        for (auto &row : rows)
        {
            const skill_type sk = row.sk;
            const bool mastered = skill_mastered(sk);
            const training_status tr = you.train[sk];
            const bool active = you.training[sk] != 0;

            tileidx_t tidx = tileidx_skill(sk,
                mastered ? TRAINING_MASTERED
                         : (!active ? TRAINING_INACTIVE : tr));
            row.icon->set_tile(tile_def(tidx));

            if (mastered)
                row.btn->card_style = MenuButton::CardStyle::SubtlePill;
            else if (tr == TRAINING_FOCUSED && active)
                row.btn->card_style = MenuButton::CardStyle::AccentSave;
            else if (active)
                row.btn->card_style = MenuButton::CardStyle::Standard;
            else
                row.btn->card_style = MenuButton::CardStyle::SubtlePill;

            const string sk_zh = zh_ui_active() ? zh_translate_text(skill_name(sk)) : skill_name(sk);
            string name_col = "darkgrey";
            if (mastered) name_col = "yellow";
            else if (enhanced_level && you.skill(sk, 10, true) < you.skill(sk, 10, false))
                name_col = active ? "lightgreen" : "green";
            else if (enhanced_level && you.skill(sk, 10, true) > you.skill(sk, 10, false))
                name_col = active ? "lightmagenta" : "magenta";
            else if (you.skill_manual_points[sk])
                name_col = "lightblue";
            else if (tr == TRAINING_FOCUSED && active)
                name_col = "white";
            else if (active)
                name_col = "lightgrey";

            string badge;
            if (mastered)
                badge = zh_ui_active() ? "<yellow>★ 满级</yellow>" : "<yellow>MAX</yellow>";
            else if (!you.can_currently_train[sk])
                badge = zh_ui_active() ? "<darkgrey>不可练</darkgrey>" : "<darkgrey>N/A</darkgrey>";
            else if (tr == TRAINING_FOCUSED && active)
                badge = zh_ui_active() ? "<yellow>★ 专注</yellow>" : "<yellow>* Focus</yellow>";
            else if (active)
                badge = zh_ui_active() ? "<white>+ 修炼</white>" : "<white>+ Train</white>";
            else
                badge = zh_ui_active() ? "<darkgrey>- 关闭</darkgrey>" : "<darkgrey>- Off</darkgrey>";

            string key_prefix = row.hotkey ? make_stringf("<darkgrey>[%c]</darkgrey> ", row.hotkey) : "";
            row.top_lbl->set_text(formatted_string::parse_string(make_stringf(
                "%s<%s>%s</%s>   %s",
                key_prefix.c_str(), name_col.c_str(), sk_zh.c_str(), name_col.c_str(),
                badge.c_str())));

            const bool real_lv = !enhanced_level;
            const int lv10 = is_exp ? exp_backup.real_skills[sk] : you.skill(sk, 10, real_lv);
            string lv_str = mastered ? to_string(lv10 / 10) : make_stringf("%.1f", lv10 / 10.0);

            string metric_str;
            if (view_mode == SKM_VIEW_NEW_LEVEL)
            {
                const int new_lv = you.skill(sk, 10, real_lv);
                if (active)
                    metric_str = make_stringf("<cyan>→ %.1f</cyan>", new_lv / 10.0);
                else
                    metric_str = "<darkgrey>未分配</darkgrey>";
            }
            else if (view_mode == SKM_VIEW_COST)
            {
                auto ratio = scaled_skill_cost(sk);
                if (mastered || ratio <= 0)
                    metric_str = "<darkgrey>--</darkgrey>";
                else
                    metric_str = make_stringf("<%s>%s%.*f</%s>",
                        you.skill_manual_points[sk] ? "lightred" : "cyan",
                        zh_ui_active() ? "消耗 " : "Cost ",
                        ratio < 100 ? 1 : 0, ratio,
                        you.skill_manual_points[sk] ? "lightred" : "cyan");
            }
            else if (view_mode == SKM_VIEW_TARGETS)
            {
                const int tgt = you.get_training_target(sk);
                if (tgt <= 0)
                    metric_str = zh_ui_active() ? "<darkgrey>目标 --</darkgrey>" : "<darkgrey>Target --</darkgrey>";
                else
                    metric_str = make_stringf("<cyan>%s%s</cyan>",
                        zh_ui_active() ? "目标 " : "Tgt ",
                        _format_skill_target(tgt).c_str());
            }
            else
            {
                if (you.training[sk])
                    metric_str = make_stringf("<brown>%s%d%%</brown>",
                        zh_ui_active() ? "训练 " : "Train ", you.training[sk]);
                else
                    metric_str = zh_ui_active() ? "<darkgrey>训练 0%</darkgrey>" : "<darkgrey>0%</darkgrey>";
            }

            const int apt = species_apt(sk, you.species);
            string apt_str = make_stringf("<white>%+d</white>", apt);
            if (apt == 0)
                apt_str = "<white>0</white>";
            if (you.skill_manual_points[sk] > 0)
                apt_str += "<lightred>+4</lightred>";

            row.bot_lbl->set_text(formatted_string::parse_string(make_stringf(
                "<lightgrey>%s%s</lightgrey>  <darkgrey>·</darkgrey>  %s  <darkgrey>·</darkgrey>  <lightgrey>%s</lightgrey>%s",
                zh_ui_active() ? "等级 " : "Lv ", lv_str.c_str(),
                metric_str.c_str(),
                zh_ui_active() ? "资质 " : "Apt ", apt_str.c_str())));

            row.btn->_queue_allocation();
        }

        if (is_exp)
            exp_backup.restore_levels();
        update_header_and_ctrls();
    };

    function<void()> rebuild_cards;
    auto activate_skill = [&](skill_type sk, bool solo_shift) {
        custom_alert.clear();
        if (help_mode)
        {
            describe_skill(sk);
            return;
        }
        if (target_mode && !is_exp && !dist_train)
        {
            _prompt_skill_target_card(sk);
            target_mode = false;
            refresh_row_contents();
            return;
        }
        if (!skill_selectable(sk))
            return;
        if (solo_shift)
            you.train.init(TRAINING_DISABLED);
        if (do_mode == SKM_DO_PRACTISE)
            set_training_status(sk, you.train[sk] ? TRAINING_DISABLED : TRAINING_ENABLED);
        else
            set_training_status(sk, (training_status)((you.train[sk] + 1) % NUM_TRAINING_STATUSES));
        reset_training();
        refresh_row_contents();
    };

    rebuild_cards = [&]() {
        rows.clear();
        hotkey_map.clear();
        auto grid = make_shared<Grid>();
        grid->stretch_h = true;

        menu_letter2 letter = '9';
        int idx = 0;
        for (int i = 0; i < ndisplayed_skills; ++i)
        {
            const skill_type sk = skill_display_order[i];
            if (sk == SK_COLUMN_BREAK || sk == SK_TITLE
                || is_invalid_skill(sk) || is_useless_skill(sk))
            {
                continue;
            }
            if (!_show_skill(sk, show_all ? SKM_SHOW_ALL : SKM_SHOW_DEFAULT))
                continue;

            int hk = 0;
            if (skill_selectable(sk))
            {
                hk = ++letter;
                hotkey_map[hk] = sk;
            }

            auto btn = make_shared<MenuButton>();
            btn->card_style = MenuButton::CardStyle::Standard;

            auto hbox = make_shared<Box>(Widget::HORZ);
            hbox->set_cross_alignment(Widget::CENTER);
            hbox->set_margin_for_sdl(6, 10);

            auto icon = make_shared<Image>(tile_def(tileidx_skill(sk, TRAINING_INACTIVE)));
            icon->set_display_size(is_narrow ? 34 : 32);
            icon->set_margin_for_sdl(0, 10, 0, 0);
            hbox->add_child(icon);

            auto txt_col = make_shared<Box>(Widget::VERT);
            txt_col->expand_h = true;
            txt_col->set_cross_alignment(Widget::STRETCH);
            auto top_lbl = make_shared<Text>();
            top_lbl->set_wrap_text(false);
            auto bot_lbl = make_shared<Text>();
            bot_lbl->set_wrap_text(false);
            bot_lbl->set_margin_for_sdl(2, 0, 0, 0);
            txt_col->add_child(top_lbl);
            txt_col->add_child(bot_lbl);
            hbox->add_child(txt_col);

            btn->set_child(hbox);
            btn->on_activate_event([&, sk](const ActivateEvent&) {
                activate_skill(sk, false);
                return true;
            });
            btn->on_mousedown_event([sk](const MouseEvent &me) {
                if (me.button() == MouseEvent::Button::Right)
                {
                    describe_skill(sk);
                    return true;
                }
                return false;
            });

            grid->add_child(btn, idx % num_cols, idx / num_cols);
            rows.push_back({ sk, hk, btn, icon, top_lbl, bot_lbl });
            ++idx;
        }

        scroller->set_child(grid);
        refresh_row_contents();
    };

    auto try_exit = [&]() {
        if (help_mode)
        {
            help_mode = false;
            custom_alert.clear();
            update_header_and_ctrls();
            return;
        }
        if (target_mode)
        {
            target_mode = false;
            custom_alert.clear();
            update_header_and_ctrls();
            return;
        }
        if (!skills_being_trained() && trainable_skills())
        {
            custom_alert = zh_ui_active()
                ? "<lightred>请至少开启一项可修炼的技能后再返回。</lightred>"
                : "<lightred>You need to enable at least one skill.</lightred>";
            if (!show_all)
            {
                bool any_vis = false;
                for (skill_type sk = SK_FIRST_SKILL; sk < NUM_SKILLS; ++sk)
                    if (_show_skill(sk, SKM_SHOW_DEFAULT) && can_enable_skill(sk))
                    {
                        any_vis = true;
                        break;
                    }
                if (!any_vis)
                {
                    show_all = true;
                    rebuild_cards();
                    return;
                }
            }
            update_header_and_ctrls();
            return;
        }
        finish_exp(true);
        done = true;
    };

    auto toggle_mode = [&]() {
        if (dist_train || is_exp || is_simple)
            return;
        custom_alert.clear();
        you.auto_training = !you.auto_training;
        Options.default_manual_training = !you.auto_training;
        Options.prefs_dirty = true;
        FixedVector<training_status, NUM_SKILLS> tmp = you.train;
        you.train = you.train_alt;
        you.train_alt = tmp;
        reset_training();
        refresh_row_contents();
    };

    auto toggle_show = [&]() {
        if (dist_train || is_simple)
            return;
        custom_alert.clear();
        show_all = !show_all;
        rebuild_cards();
    };

    auto toggle_view = [&]() {
        if (is_exp)
            return;
        custom_alert.clear();
        target_mode = false;
        if (view_mode == SKM_VIEW_TRAINING)
            view_mode = SKM_VIEW_COST;
        else if (view_mode == SKM_VIEW_COST && !dist_train)
            view_mode = SKM_VIEW_TARGETS;
        else
            view_mode = SKM_VIEW_TRAINING;
        you.skill_menu_view = view_mode;
        refresh_row_contents();
    };

    auto toggle_do_or_target = [&]() {
        custom_alert.clear();
        if (view_mode == SKM_VIEW_TARGETS && !is_exp && !dist_train)
        {
            help_mode = false;
            target_mode = !target_mode;
            update_header_and_ctrls();
            return;
        }
        if (is_exp || dist_train || is_simple || Options.skill_focus != SKM_FOCUS_TOGGLE)
            return;
        do_mode = (do_mode == SKM_DO_FOCUS) ? SKM_DO_PRACTISE : SKM_DO_FOCUS;
        you.skill_menu_do = do_mode;
        refresh_row_contents();
    };

    auto toggle_help = [&]() {
        custom_alert.clear();
        target_mode = false;
        if (!help_mode)
        {
            help_mode = true;
            update_header_and_ctrls();
        }
        else
        {
            if (!is_simple)
                show_skill_menu_help();
            help_mode = false;
            update_header_and_ctrls();
        }
    };

    btn_mode.btn->on_activate_event([&](const ActivateEvent&) { toggle_mode(); return true; });
    btn_show.btn->on_activate_event([&](const ActivateEvent&) { toggle_show(); return true; });
    btn_view.btn->on_activate_event([&](const ActivateEvent&) { toggle_view(); return true; });
    btn_do.btn->on_activate_event([&](const ActivateEvent&) { toggle_do_or_target(); return true; });
    btn_help.btn->on_activate_event([&](const ActivateEvent&) { toggle_help(); return true; });
    btn_done.btn->on_activate_event([&](const ActivateEvent&) { try_exit(); return true; });

    rebuild_cards();

    auto popup = make_shared<ui::Popup>(vbox);
    popup->set_expand_width(true);
    popup->on_keydown_event([&](const KeyEvent &ev) {
        const int keyn = numpad_to_regular(ev.key(), true);
        if (keyn == CK_UP || keyn == CK_DOWN || keyn == CK_PGUP || keyn == CK_PGDN
            || keyn == CK_HOME || keyn == CK_END)
        {
            return scroller->on_event(ev);
        }
        if (keyn == '/') { toggle_mode(); return true; }
        if (keyn == '*') { toggle_show(); return true; }
        if (keyn == '!') { toggle_view(); return true; }
        if (keyn == '|' || keyn == '\t') { toggle_do_or_target(); return true; }
        if (keyn == '?') { toggle_help(); return true; }
        if (keyn == '_' && any_changed)
        {
            enhanced_level = !enhanced_level;
            refresh_row_contents();
            return true;
        }
        if (keyn == '=' && !is_exp && !dist_train)
        {
            view_mode = SKM_VIEW_TARGETS;
            you.skill_menu_view = view_mode;
            help_mode = false;
            target_mode = true;
            refresh_row_contents();
            return true;
        }
        if (keyn == '-' && view_mode == SKM_VIEW_TARGETS && !is_exp && !dist_train)
        {
            you.clear_training_targets();
            target_mode = false;
            refresh_row_contents();
            return true;
        }
        if (keyn == CK_ESCAPE || (keyn == CK_ENTER && is_exp)
            || ui::key_exits_popup(keyn, true))
        {
            try_exit();
            return true;
        }
        const int lower = tolower_safe(keyn);
        auto it = hotkey_map.find(lower);
        if (it != hotkey_map.end())
        {
            activate_skill(it->second, keyn >= 'A' && keyn <= 'Z');
            return true;
        }
        if (!is_exp && keyn == ' ')
        {
            try_exit();
            return true;
        }
        return true;
    });

    ui::run_layout(std::move(popup), done);
    if (!done)
        finish_exp(false);
}
#endif

void skill_menu(int flag, int exp)
{
    // experience potion; you may elect to put experience in normally
    // untrainable skills (e.g. skills that your god hates). The only
    // case where we abort is if all in-principle trainable skills are maxed.
    if (flag & SKMF_EXPERIENCE && !trainable_skills(true))
    {
        mpr("You feel omnipotent.");
        return;
    }

    unwind_bool xp_gain(crawl_state.simulating_xp_gain, flag & SKMF_EXPERIENCE);

    // notify the player again
    you.received_noskill_warning = false;

    you.exp_available += exp;

#ifdef USE_TILE_LOCAL
    _run_skill_card_menu(flag);
    return;
#endif

    bool done = false;
    auto skill_menu_ui = make_shared<UISkillMenu>(flag);
    auto popup = make_shared<ui::Popup>(skill_menu_ui);

    skill_menu_ui->on_keydown_event([&done, &skill_menu_ui](const KeyEvent& ev) {
        const auto keyn = numpad_to_regular(ev.key(), true);

        skill_menu_ui->_expose();

        if (!skm.process_key(keyn))
        {
            switch (keyn)
            {
            case CK_UP:
            case CK_DOWN:
            case CK_LEFT:
            case CK_RIGHT:
                return true;
            case CK_ENTER:
                if (!skm.is_set(SKMF_EXPERIENCE))
                    return true;
            // Fallthrough. In experience mode, you can exit with enter.
            case CK_ESCAPE:
                // Escape cancels help if it is being displayed.
                if (skm.is_set(SKMF_HELP))
                {
                    skm.cancel_help();
                    return true;
                }
                else if (skm.is_set(SKMF_SET_TARGET))
                {
                    skm.cancel_set_target();
                    return true;
                }
            // Fallthrough
            default:
                if (ui::key_exits_popup(keyn, true) && skm.exit(false))
                    return done = true;
                // Don't exit from !experience on random keys.
                if (!skm.is_set(SKMF_EXPERIENCE) && skm.exit(false))
                    return done = true;
            }
        }
        else
        {
            vector<MenuItem*> selection = skm.get_selected_items();
            skm.clear_selections();
            // There should only be one selection, otherwise something broke
            if (selection.size() != 1)
                return true;
            int sel_id = selection.at(0)->get_id();
            if (sel_id == SKM_HELP)
                skm.help();
            else if (sel_id == SKM_CLEAR_TARGETS)
                skm.clear_targets();
            else if (sel_id == SKM_SET_TARGET)
                skm.set_target_mode();
            else if (sel_id < 0)
            {
                if (sel_id <= SKM_SWITCH_FIRST)
                    skm.toggle((skill_menu_switch)sel_id);
                else
                    dprf("Unhandled menu switch %d", sel_id);
            }
            else
            {
                skill_type sk = static_cast<skill_type>(sel_id);
                ASSERT(!is_invalid_skill(sk));
                skm.select(sk, keyn);
                skill_menu_ui->_expose();
            }
        }

        return true;
    });

#ifdef USE_TILE_WEB
    tiles_crt_popup show_as_popup("skills");
#endif
    // XXX: this is, in theory, an arbitrary initial height. In practice,
    // there's a bug where an item in the MenuFreeform stays at its original
    // position even after skm.init is called again, crashing when the screen
    // size is actually too small; ideally, the skill menu will get rewritten
    // to use the new ui framework; until then, this fixes the crash.
    skm.init(flag, MIN_LINES);

    // Calling a user lua function here to let players automatically accept
    // the given skill distribution for a potion of experience.
    if (skm.is_set(SKMF_EXPERIENCE)
        && clua.callbooleanfn(false, "auto_experience", nullptr)
        && skm.exit(false))
    {
        return;
    }

    ui::run_layout(std::move(popup), done);

    skm.clear();
}
