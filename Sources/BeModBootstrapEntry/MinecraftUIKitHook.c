#include "BeModBootstrapEntry.h"
#include <objc/message.h>
#include <objc/runtime.h>
#include <dispatch/dispatch.h>
#include <TargetConditionals.h>

#if TARGET_OS_IOS
#include <stdbool.h>
#include <os/log.h>

typedef void (*ViewDidLoadIMP)(id, SEL);
extern void BeModAttachOverlayToView(void *hostView);

static ViewDidLoadIMP bemod_original_view_did_load = NULL;
static volatile int32_t bemod_hook_installed = 0;
static int32_t bemod_install_attempts = 0;
static volatile int32_t bemod_view_entry_called = 0;

#define BEMOD_HOOK_RETRY_LIMIT 40
#define BEMOD_HOOK_RETRY_DELAY (250 * NSEC_PER_MSEC)

static bool bemod_is_subclass_of(id object, Class base) {
    if (!object || !base) return false;
    for (Class cls = object_getClass(object); cls; cls = class_getSuperclass(cls)) {
        if (cls == base) return true;
    }
    return false;
}

static void bemod_view_did_load(id self, SEL selector) {
    ViewDidLoadIMP original = bemod_original_view_did_load;
    if (original) original(self, selector);

    Class view_controller = objc_getClass("UIViewController");
    if (!bemod_is_subclass_of(self, view_controller)) return;

    if (!__atomic_exchange_n(&bemod_view_entry_called, 1, __ATOMIC_ACQ_REL)) {
        BeModMinecraftEntryV1();
    }

    id (*send_view)(id, SEL) = (id (*)(id, SEL))objc_msgSend;
    id host_view = send_view(self, sel_registerName("view"));
    if (host_view) BeModAttachOverlayToView((void *)host_view);
}

static bool bemod_install_controller_hook(void) {
    if (__atomic_load_n(&bemod_hook_installed, __ATOMIC_ACQUIRE)) return true;

    /* Exact class and selector recovered from Minecraft 1.26.71 metadata. */
    Class target = objc_getClass("minecraftpeViewControllerBase");
    Class base = objc_getClass("UIViewController");
    SEL selector = sel_registerName("viewDidLoad");
    if (!target || !base) return false;

    bool is_controller = false;
    for (Class cls = target; cls; cls = class_getSuperclass(cls)) {
        if (cls == base) { is_controller = true; break; }
    }
    if (!is_controller) {
        os_log_with_type(OS_LOG_DEFAULT, OS_LOG_TYPE_ERROR,
                         "[BeMod] Minecraft host class is not a UIViewController; entry hook refused");
        return true;
    }

    Method method = class_getInstanceMethod(target, selector);
    /*
     * A class can become visible before all of its runtime metadata/categories
     * are ready. Keep retrying when the selector is absent instead of silently
     * abandoning the only installation attempt.
     */
    if (!method) return false;

    IMP previous = method_getImplementation(method);
    if (!previous) {
        os_log_with_type(OS_LOG_DEFAULT, OS_LOG_TYPE_ERROR,
                         "[BeMod] Minecraft viewDidLoad has no implementation; entry hook refused");
        return true;
    }

    /*
     * Publish the original IMP before replacing the method. Once the runtime
     * exposes the replacement, another thread may enter it immediately.
     */
    bemod_original_view_did_load = (ViewDidLoadIMP)previous;
    class_replaceMethod(target, selector, (IMP)bemod_view_did_load,
                        method_getTypeEncoding(method));
    __atomic_store_n(&bemod_hook_installed, 1, __ATOMIC_RELEASE);
    os_log_with_type(OS_LOG_DEFAULT, OS_LOG_TYPE_DEFAULT,
                     "[BeMod] Minecraft viewDidLoad entry hook installed (1.26.71)");
    return true;
}

static void bemod_install_on_main_queue(void *context) {
    (void)context;
    if (__atomic_load_n(&bemod_hook_installed, __ATOMIC_ACQUIRE)) return;
    if (bemod_install_controller_hook()) return;

    if (++bemod_install_attempts >= BEMOD_HOOK_RETRY_LIMIT) {
        os_log_with_type(OS_LOG_DEFAULT, OS_LOG_TYPE_ERROR,
                         "[BeMod] Minecraft entry hook retry limit reached");
        return;
    }
    dispatch_after_f(dispatch_time(DISPATCH_TIME_NOW, BEMOD_HOOK_RETRY_DELAY),
                     dispatch_get_main_queue(), NULL, bemod_install_on_main_queue);
}

void BeModInstallMinecraftUIKitHook(void) {
    dispatch_async_f(dispatch_get_main_queue(), NULL, bemod_install_on_main_queue);
}
#endif
