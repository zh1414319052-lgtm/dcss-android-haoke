#pragma once

#include <cstdarg>
#include <string>
#include "format.h"

// Returns true iff the game is currently running in Simplified Chinese mode.
bool zh_ui_active();

// Translates a plain UI / menu / message string to Simplified Chinese when
// zh_ui_active() is true; returns the input unchanged otherwise.
std::string zh_translate_text(const std::string &text);

// Translates a formatted_string while preserving colour/background operations.
formatted_string zh_translate_formatted(const formatted_string &fs);

// Translates a gameplay log message (mpr/mprf) when in Chinese mode.
std::string zh_translate_message(const std::string &msg);

// Pre-format template translation for mprf/do_message_print.
// Returns true and fills out_zh if `format` matched the external Chinese template dictionary.
bool zh_try_vformat_message(const char *format, va_list argp, std::string &out_zh);

// Translates a noun/entity phrase (monster, item, spell, god, feature, ego, etc.),
// cleanly handling English articles (the/a/an/your), enchantments (+N), quantities and possessives.
std::string zh_translate_entity_phrase(const std::string &phrase);

// Translates an arbitrary printf %s argument (verbs, auxiliaries, inflection suffixes,
// adverbs, prepositional sub-clauses, or entity phrases) so vformat templates never leak English.
std::string zh_translate_vformat_arg(const std::string &arg);

// Translates DCSS player skill/conduct/god titles (e.g. "Shield-Bearer" -> "持盾者").
std::string zh_translate_player_title(const std::string &title);

// Translates simple_monster_message(mons, event) when in Chinese mode.
std::string zh_format_monster_event(const std::string &mon_name, bool possessive, const char *event);

// Translates simple_god_message(event) when in Chinese mode.
std::string zh_format_god_event(const std::string &god_name, bool possessive, const char *event);

// Translates yesno() / confirm_prompt() prompts when in Chinese mode.
std::string zh_translate_yesno_prompt(const std::string &prompt);

// Translates melee attack verbs & humorous degree phrases for melee_attack::announce_hit().
std::string zh_translate_attack_verb(const std::string &verb);
std::string zh_translate_verb_degree(const std::string &deg);

// Translates monster speech verb from sound_list ("says", "shouts", "roars", ...).
std::string zh_translate_sound_verb(const std::string &verb);

// Runtime leak audit hook (active only when HAOKE_ZH_AUDIT is defined during QA sweeps).
void zh_audit_check_leak(const char *source, const std::string &text);
