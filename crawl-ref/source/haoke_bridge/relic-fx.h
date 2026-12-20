#pragma once

// Only the thread running the game observes an action. A cancelled chooser,
// abandoned turn, thrown exception or disconnected game destroys this scope.
// Never consult a visual effect to resolve an action.
struct bolt;
class relic_fx
{
public:
    relic_fx(int family, int subtype, coord_def start);
    ~relic_fx();
    relic_fx(const relic_fx&) = delete;
    relic_fx &operator=(const relic_fx&) = delete;

    static relic_fx *active();
    void bind(const bolt &ray, coord_def aim);
    bool owns(const bolt &ray) const { return observed == &ray; }
    void impact(const bolt &ray, coord_def stop);
    void contact(coord_def where, int result);
    void mark(coord_def where);
    void commit();
    const char *power() const { return art; }
    unsigned int id() const { return serial; }

private:
    relic_fx *previous;
    const char *source;
    const char *art;
    unsigned int serial;
    const bolt *observed = nullptr;
    coord_def origin;
    coord_def destination;
    int outcome = 0; // 0 released, 1 visible effect, -1 resisted or unaffected
    bool landed = false;
    bool written = false;
    coord_def route[20], marks[18];
    int steps = 0, points = 0;
};
