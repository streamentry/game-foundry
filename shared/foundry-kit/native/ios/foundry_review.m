// The system review request for Godot 4.7 iOS exports, as a GDExtension with no third-party code.
// Registers the singleton "StoreKitReview" with one method, request_review() -> bool.
// When to ask is decided by review_gate.gd; this file only passes one request to StoreKit.
#import <Foundation/Foundation.h>
#import <StoreKit/StoreKit.h>
#import <TargetConditionals.h>
#if TARGET_OS_IPHONE
#import <UIKit/UIKit.h>
#endif
#include <string.h>
#include "gdextension_interface.h"

typedef struct { void *opaque; } GDName; // StringName and String are one pointer on 64-bit builds

static GDExtensionClassLibraryPtr library;
static GDExtensionInterfaceStringNameNewWithLatin1Chars new_name;
static GDExtensionInterfaceStringNewWithLatin1Chars new_string;
static GDExtensionInterfaceClassdbConstructObject2 construct;
static GDExtensionInterfaceObjectSetInstance set_instance;
static GDExtensionInterfaceClassdbRegisterExtensionClass5 register_class;
static GDExtensionInterfaceClassdbRegisterExtensionClassMethod register_method;
static GDExtensionInterfaceClassdbUnregisterExtensionClass unregister_class;
static GDExtensionInterfaceClassdbGetMethodBind get_method;
static GDExtensionInterfaceObjectMethodBindPtrcall ptrcall;
static GDExtensionInterfaceGlobalGetSingleton get_singleton;
static GDExtensionInterfaceObjectDestroy destroy;
static GDExtensionVariantFromTypeConstructorFunc variant_from_bool;

static GDName class_name, parent_name, method_name, singleton_name, engine_name, empty_name;
static GDName empty_string;
static GDExtensionObjectPtr instance;

/// True when the request was handed to StoreKit. The system alone decides whether anything appears.
static GDExtensionBool request_review(void) {
#if TARGET_OS_IPHONE
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if ([scene isKindOfClass:UIWindowScene.class] && scene.activationState == UISceneActivationStateForegroundActive) {
            [SKStoreReviewController requestReviewInScene:(UIWindowScene *)scene];
            return 1;
        }
    }
#endif
    return 0;
}

static void method_call(void *data, GDExtensionClassInstancePtr self, const GDExtensionConstVariantPtr *args, GDExtensionInt count, GDExtensionVariantPtr ret, GDExtensionCallError *error) {
    if (count != 0) {
        error->error = GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS;
        error->expected = 0;
        return;
    }
    GDExtensionBool handed_over = request_review();
    variant_from_bool(ret, &handed_over);
}

static void method_ptrcall(void *data, GDExtensionClassInstancePtr self, const GDExtensionConstTypePtr *args, GDExtensionTypePtr ret) {
    *(GDExtensionBool *)ret = request_review();
}

static GDExtensionObjectPtr create_instance(void *data, GDExtensionBool notify) {
    GDExtensionObjectPtr object = construct(&parent_name);
    set_instance(object, &class_name, object);
    return object;
}

static void free_instance(void *data, GDExtensionClassInstancePtr self) {}

static void initialize(void *data, GDExtensionInitializationLevel level) {
    if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
    new_name(&class_name, "FoundryStoreKitReview", 0);
    new_name(&parent_name, "Object", 0);
    new_name(&method_name, "request_review", 0);
    new_name(&singleton_name, "StoreKitReview", 0);
    new_name(&engine_name, "Engine", 0);
    new_name(&empty_name, "", 0);
    new_string(&empty_string, "");

    GDExtensionClassCreationInfo5 info;
    memset(&info, 0, sizeof info);
    info.is_exposed = 1;
    info.create_instance_func = create_instance;
    info.free_instance_func = free_instance;
    register_class(library, &class_name, &parent_name, &info);

    GDExtensionPropertyInfo returned = { GDEXTENSION_VARIANT_TYPE_BOOL, &empty_name, &empty_name, 0, &empty_string, 6 };
    GDExtensionClassMethodInfo method;
    memset(&method, 0, sizeof method);
    method.name = &method_name;
    method.call_func = method_call;
    method.ptrcall_func = method_ptrcall;
    method.method_flags = GDEXTENSION_METHOD_FLAGS_DEFAULT;
    method.has_return_value = 1;
    method.return_value_info = &returned;
    register_method(library, &class_name, &method);

    instance = create_instance(NULL, 1);
    GDName bind_name;
    new_name(&bind_name, "register_singleton", 0);
    GDExtensionConstTypePtr args[2] = { &singleton_name, &instance };
    ptrcall(get_method(&engine_name, &bind_name, 965313290), get_singleton(&engine_name), args, NULL);
}

static void deinitialize(void *data, GDExtensionInitializationLevel level) {
    if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
    GDName bind_name;
    new_name(&bind_name, "unregister_singleton", 0);
    GDExtensionConstTypePtr args[1] = { &singleton_name };
    ptrcall(get_method(&engine_name, &bind_name, 3304788590), get_singleton(&engine_name), args, NULL);
    destroy(instance);
    instance = NULL;
    unregister_class(library, &class_name);
}

__attribute__((visibility("default")))
GDExtensionBool foundry_review_init(GDExtensionInterfaceGetProcAddress get, GDExtensionClassLibraryPtr p_library, GDExtensionInitialization *out) {
    library = p_library;
    new_name = (GDExtensionInterfaceStringNameNewWithLatin1Chars)get("string_name_new_with_latin1_chars");
    new_string = (GDExtensionInterfaceStringNewWithLatin1Chars)get("string_new_with_latin1_chars");
    construct = (GDExtensionInterfaceClassdbConstructObject2)get("classdb_construct_object2");
    set_instance = (GDExtensionInterfaceObjectSetInstance)get("object_set_instance");
    register_class = (GDExtensionInterfaceClassdbRegisterExtensionClass5)get("classdb_register_extension_class5");
    register_method = (GDExtensionInterfaceClassdbRegisterExtensionClassMethod)get("classdb_register_extension_class_method");
    unregister_class = (GDExtensionInterfaceClassdbUnregisterExtensionClass)get("classdb_unregister_extension_class");
    get_method = (GDExtensionInterfaceClassdbGetMethodBind)get("classdb_get_method_bind");
    ptrcall = (GDExtensionInterfaceObjectMethodBindPtrcall)get("object_method_bind_ptrcall");
    get_singleton = (GDExtensionInterfaceGlobalGetSingleton)get("global_get_singleton");
    destroy = (GDExtensionInterfaceObjectDestroy)get("object_destroy");
    GDExtensionInterfaceGetVariantFromTypeConstructor from = (GDExtensionInterfaceGetVariantFromTypeConstructor)get("get_variant_from_type_constructor");
    if (!new_name || !new_string || !construct || !set_instance || !register_class || !register_method || !unregister_class || !get_method || !ptrcall || !get_singleton || !destroy || !from) return 0;
    variant_from_bool = from(GDEXTENSION_VARIANT_TYPE_BOOL);
    out->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
    out->userdata = NULL;
    out->initialize = initialize;
    out->deinitialize = deinitialize;
    return 1;
}
