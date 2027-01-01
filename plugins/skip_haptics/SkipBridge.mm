#import <Foundation/Foundation.h>
#import "SkipFeedback-Swift.h"

#include "core/config/engine.h"
#include "core/object/class_db.h"
#include "core/object/object.h"

class SkipHaptics final : public Object {
    GDCLASS(SkipHaptics, Object);

    SSFeedback *__strong feedback = [[SSFeedback alloc] init];

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("set_active", "active"), &SkipHaptics::set_active);
        ClassDB::bind_method(D_METHOD("pulse", "gain", "sharpness", "width", "count"), &SkipHaptics::pulse);
        ClassDB::bind_method(D_METHOD("surf_update", "intensity"), &SkipHaptics::surf_update);
        ClassDB::bind_method(D_METHOD("surf_stop"), &SkipHaptics::surf_stop);
    }

public:
    void set_active(bool active) {
        [feedback setFeedbackActive:active];
    }

    bool pulse(double gain, double sharpness, double width, int count) {
        return [feedback pulse:float(gain) sharpness:float(sharpness) duration:width count:count];
    }

    void surf_update(double intensity) {
        [feedback updateSurf:float(intensity)];
    }

    void surf_stop() {
        [feedback stopSurf];
    }
};

static SkipHaptics *driver = nullptr;

// Godot generates C++ declarations in the Xcode project for these two symbols.
void initialize_skip_haptics() {
    if (driver) {
        return;
    }
    GDREGISTER_ABSTRACT_CLASS(SkipHaptics);
    driver = memnew(SkipHaptics);
    Engine::get_singleton()->add_singleton(Engine::Singleton("SkipHaptics", driver));
}

void deinitialize_skip_haptics() {
    if (!driver) {
        return;
    }
    driver->set_active(false);
    Engine::get_singleton()->remove_singleton("SkipHaptics");
    memdelete(driver);
    driver = nullptr;
}
