#include "AppHdr.h"
#ifdef USE_HAOKE_BRIDGE
#include "haoke_bridge/relic-fx.h"
#include "beam.h"
#include "coord.h"
#include "item-prop-enum.h"
#include "player.h"
#include "potion-type.h"
#include "tileweb.h"
#include "stringutil.h"

// Stable, non-localized keys. Subtype numbers are save-version dependent and
// must never become part of the presentation protocol.
namespace
{
thread_local relic_fx *current_cast = nullptr;
thread_local unsigned int seq = 0;

const char *power_key(int family, int type)
{
    switch (family)
    {
    case OBJ_WANDS:
        switch (type)
        {
        case WAND_FLAME:       return "flame";
        case WAND_PARALYSIS:   return "paralyse";
        case WAND_DIGGING:     return "dig";
        case WAND_ICEBLAST:    return "iceblast";
        case WAND_POLYMORPH:   return "morph";
        case WAND_CHARMING:    return "charm";
        case WAND_ACID:        return "acid";
        case WAND_MINDBURST:   return "mindburst";
        case WAND_LIGHT:       return "light";
        case WAND_QUICKSILVER: return "quicksilver";
        case WAND_ROOTS:       return "roots";
        case WAND_WARPING:     return "warp";
        default:               return "";
        }
    case OBJ_POTIONS:
        switch (type)
        {
        case POT_CURING:        return "cure";
        case POT_HEAL_WOUNDS:   return "heal";
        case POT_HASTE:         return "haste";
        case POT_MIGHT:         return "might";
        case POT_BRILLIANCE:    return "brilliance";
        case POT_ATTRACTION:    return "attract";
        case POT_ENLIGHTENMENT: return "enlighten";
        case POT_CANCELLATION:  return "cancel";
        case POT_AMBROSIA:      return "ambrosia";
        case POT_INVISIBILITY:  return "veil";
        case POT_MOONSHINE:     return "moonshine";
        case POT_EXPERIENCE:    return "experience";
        case POT_MAGIC:         return "magic";
        case POT_BERSERK_RAGE:  return "rage";
        case POT_MUTATION:      return "mutate";
        case POT_RESISTANCE:    return "resist";
        case POT_LIGNIFY:       return "bark";
        default:                return "";
        }
    case OBJ_SCROLLS:
        switch (type)
        {
        case SCR_IDENTIFY:       return "identify";
        case SCR_TELEPORTATION:  return "teleport";
        case SCR_FEAR:           return "fear";
        case SCR_NOISE:          return "noise";
        case SCR_SUMMONING:      return "summon";
        case SCR_ENCHANT_WEAPON: return "hone";
        case SCR_ENCHANT_ARMOUR: return "temper";
        case SCR_TORMENT:        return "torment";
        case SCR_IMMOLATION:     return "immolate";
        case SCR_BLINKING:       return "blink";
        case SCR_REVELATION:     return "reveal";
        case SCR_FOG:            return "fog";
        case SCR_ACQUIREMENT:    return "acquire";
        case SCR_BRAND_WEAPON:   return "brand";
        case SCR_VULNERABILITY:  return "expose";
        case SCR_SILENCE:        return "silence";
        case SCR_AMNESIA:        return "forget";
        case SCR_POISON:         return "venom";
        case SCR_BUTTERFLIES:    return "butterflies";
        default:                 return "";
        }
    case OBJ_MISCELLANY:
        switch (type)
        {
        case MISC_HORN_OF_GERYON:      return "horn";
        case MISC_BOX_OF_BEASTS:       return "beasts";
        case MISC_LIGHTNING_ROD:       return "thunder";
        case MISC_QUAD_DAMAGE:         return "quad";
        case MISC_PHIAL_OF_FLOODS:     return "flood";
        case MISC_SACK_OF_SPIDERS:     return "spiders";
        case MISC_ZIGGURAT:            return "zig";
        case MISC_GRAVITAMBOURINE:     return "gravity";
        case MISC_PHANTOM_MIRROR:      return "mirror";
        case MISC_TIN_OF_TREMORSTONES: return "tremor";
        case MISC_CONDENSER_VANE:      return "condense";
        default:                       return "";
        }
    case OBJ_BAUBLES: return "flux";
    default:          return "";
    }
}

string coords(const coord_def *spots, int count)
{
    string s;
    for (int i = 0; i < count; ++i)
        s += make_stringf("%s[%d,%d]", i ? "," : "", spots[i].x, spots[i].y);
    return s;
}

bool visible_square(coord_def p)
{
    return map_bounds(p) && you.see_cell(p);
}
}

relic_fx::relic_fx(int family, int subtype, coord_def start)
    : previous(current_cast),
      source(family == OBJ_WANDS ? "wand" : family == OBJ_SCROLLS ? "scroll"
           : family == OBJ_POTIONS ? "potion" : "device"),
      art(power_key(family, subtype)), serial(++seq), origin(start), destination(start)
{
    current_cast = this;
}

relic_fx::~relic_fx()
{
    current_cast = previous;
}

relic_fx *relic_fx::active()
{
    return current_cast && *current_cast->art && !current_cast->written
         ? current_cast : nullptr;
}

void relic_fx::bind(const bolt &ray, coord_def aim)
{
    observed = &ray;
    if (visible_square(aim))
        destination = aim;
}

void relic_fx::impact(const bolt &ray, coord_def stop)
{
    if (!owns(ray) || ray.is_tracer() || ray.affects_nothing)
        return;
    // Stop at the first unseen location. Never describe the map behind it.
    steps = 0;
    for (const auto &p : ray.path_taken)
    {
        if (p == origin && !steps)
            continue;
        if (!visible_square(p) || steps == 20)
        {
            destination = steps ? route[steps - 1] : origin;
            return;
        }
        if (steps == 0 || route[steps - 1] != p)
            route[steps++] = p;
        if (p == stop)
            break;
    }
    landed = visible_square(stop);
    destination = landed ? stop : steps ? route[steps - 1] : origin;
}

void relic_fx::contact(coord_def where, int result)
{
    if (visible_square(where))
    {
        if (result > outcome || outcome == 0)
            outcome = result;
        if (result != 0)
            mark(where);
    }
}

void relic_fx::mark(coord_def where)
{
    if (points < 18 && visible_square(where))
    {
        for (int i = 0; i < points; i++)
            if (marks[i] == where)
                return;
        marks[points++] = where;
    }
}

void relic_fx::commit()
{
    if (written || !*art || !tiles.has_receivers())
        return;
    written = true;
    if (strcmp(source, "scroll") == 0)
        destination = you.pos();
    // Well below TilesFramework's 2048-byte single-message bound even in a
    // room full of monsters. No pointers to items survive consumption.
    tiles.send_message(
        "{\"msg\":\"haoke_fx\",\"kind\":\"relic\",\"via\":\"%s\",\"art\":\"%s\",\"cast\":%u,"
        "\"ax\":%d,\"ay\":%d,\"dx\":%d,\"dy\":%d,\"result\":%d,\"ground\":%s,"
        "\"route\":[%s],\"marks\":[%s]}",
        source, art, serial, origin.x, origin.y, destination.x, destination.y,
        outcome, landed ? "true" : "false", coords(route, steps).c_str(),
        coords(marks, points).c_str());
}
#endif
