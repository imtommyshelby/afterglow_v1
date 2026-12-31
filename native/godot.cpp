// The door between Godot and the sound code. One class, NativeSound, with two functions:
// ask(what, value) gives text, bytes(what, value) gives data. See core.cpp for what can be asked.
#include "core.h"
#include "gdextension_interface.h"

static GDExtensionInterfaceVariantNewNil variant_nil;
static GDExtensionInterfaceStringNewWithUtf8CharsAndLen2 string_new;
static GDExtensionInterfaceStringToUtf8Chars string_read;
static GDExtensionInterfaceStringNameNewWithLatin1Chars name_new;
static GDExtensionInterfacePackedByteArrayOperatorIndex bytes_at;
static GDExtensionInterfaceClassdbConstructObject2 construct;
static GDExtensionInterfaceObjectSetInstance set_instance;
static GDExtensionInterfaceClassdbRegisterExtensionClass4 register_class;
static GDExtensionInterfaceClassdbRegisterExtensionClassMethod register_method;
static GDExtensionInterfaceClassdbUnregisterExtensionClass unregister_class;
static GDExtensionVariantFromTypeConstructorFunc variant_from_string, variant_from_bytes;
static GDExtensionTypeFromVariantConstructorFunc string_from_variant;
static GDExtensionPtrConstructor bytes_new, string_empty;
static GDExtensionPtrDestructor string_free, bytes_free, name_free;
static GDExtensionPtrBuiltInMethod bytes_resize;
static GDExtensionClassLibraryPtr library;

struct Name {
	alignas(8) uint8_t data[8];
	Name(const char *text) { name_new(data, text, false); }
	~Name() { name_free(data); }
};

static std::string read(GDExtensionConstStringPtr s) {
	int64_t size = string_read(s, nullptr, 0);
	std::string out((size_t)size, 0);
	string_read(s, &out[0], size);
	return out;
}

static void answer_text(const std::string &what, const std::string &value, void *out) {
	std::string text = sound::ask(what, value);
	string_new(out, text.data(), (GDExtensionInt)text.size());
}

static void answer_bytes(const std::string &what, const std::string &value, void *out) {
	std::vector<uint8_t> data;
	sound::bytes(what, value, data);
	bytes_new(out, nullptr);
	if (data.empty()) {
		return;
	}
	int64_t size = (int64_t)data.size(), done = 0;
	const void *args[1] = {&size};
	bytes_resize(out, args, &done, 1);
	std::copy(data.begin(), data.end(), bytes_at(out, 0));
}

static void call(void *kind, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt count, GDExtensionVariantPtr out, GDExtensionCallError *error) {
	if (count != 2) {
		error->error = count < 2 ? GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS : GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS;
		error->expected = 2;
		return;
	}
	error->error = GDEXTENSION_CALL_OK;
	std::string text[2];
	for (int i = 0; i < 2; i++) {
		alignas(8) uint8_t s[8];
		string_from_variant(s, const_cast<void *>(args[i]));
		text[i] = read(s);
		string_free(s);
	}
	alignas(8) uint8_t result[16];
	if (kind) {
		answer_bytes(text[0], text[1], result);
		variant_from_bytes(out, result);
		bytes_free(result);
	} else {
		answer_text(text[0], text[1], result);
		variant_from_string(out, result);
		string_free(result);
	}
}

static void fast_call(void *kind, GDExtensionClassInstancePtr, const GDExtensionConstTypePtr *args, GDExtensionTypePtr out) {
	std::string what = read(args[0]), value = read(args[1]);
	if (kind) {
		bytes_free(out);
		answer_bytes(what, value, out);
	} else {
		string_free(out);
		answer_text(what, value, out);
	}
}

static GDExtensionObjectPtr create(void *, GDExtensionBool) {
	Name parent("RefCounted"), self("NativeSound");
	GDExtensionObjectPtr object = construct(parent.data);
	static int nothing;
	set_instance(object, self.data, &nothing);
	return object;
}

static void destroy(void *, GDExtensionClassInstancePtr) {}

static void add_method(const char *name, bool gives_bytes) {
	Name self("NativeSound"), method(name), none(""), first("what"), second("value");
	alignas(8) uint8_t empty[8];
	string_empty(empty, nullptr);
	GDExtensionPropertyInfo gives = {gives_bytes ? GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY : GDEXTENSION_VARIANT_TYPE_STRING, none.data, none.data, 0, empty, 6};
	GDExtensionPropertyInfo takes[2] = {
		{GDEXTENSION_VARIANT_TYPE_STRING, first.data, none.data, 0, empty, 6},
		{GDEXTENSION_VARIANT_TYPE_STRING, second.data, none.data, 0, empty, 6}};
	GDExtensionClassMethodArgumentMetadata plain[2] = {GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE, GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE};
	GDExtensionClassMethodInfo info = {};
	info.name = method.data;
	info.method_userdata = gives_bytes ? (void *)1 : nullptr;
	info.call_func = call;
	info.ptrcall_func = fast_call;
	info.method_flags = GDEXTENSION_METHOD_FLAG_NORMAL;
	info.has_return_value = true;
	info.return_value_info = &gives;
	info.return_value_metadata = GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;
	info.argument_count = 2;
	info.arguments_info = takes;
	info.arguments_metadata = plain;
	register_method(library, self.data, &info);
	string_free(empty);
}

static void start(void *, GDExtensionInitializationLevel level) {
	if (level != GDEXTENSION_INITIALIZATION_SCENE) {
		return;
	}
	Name self("NativeSound"), parent("RefCounted");
	GDExtensionClassCreationInfo4 info = {};
	info.is_exposed = true;
	info.create_instance_func = create;
	info.free_instance_func = destroy;
	register_class(library, self.data, parent.data, &info);
	add_method("ask", false);
	add_method("bytes", true);
}

static void finish(void *, GDExtensionInitializationLevel level) {
	if (level == GDEXTENSION_INITIALIZATION_SCENE) {
		sound::stop_everything();
		Name self("NativeSound");
		unregister_class(library, self.data);
	}
}

#ifdef _WIN32
#define EXPORT extern "C" __declspec(dllexport)
#else
#define EXPORT extern "C" __attribute__((visibility("default")))
#endif

EXPORT GDExtensionBool afterglow_sound_init(GDExtensionInterfaceGetProcAddress get, GDExtensionClassLibraryPtr lib, GDExtensionInitialization *init) {
	library = lib;
	variant_nil = (GDExtensionInterfaceVariantNewNil)get("variant_new_nil");
	string_new = (GDExtensionInterfaceStringNewWithUtf8CharsAndLen2)get("string_new_with_utf8_chars_and_len2");
	string_read = (GDExtensionInterfaceStringToUtf8Chars)get("string_to_utf8_chars");
	name_new = (GDExtensionInterfaceStringNameNewWithLatin1Chars)get("string_name_new_with_latin1_chars");
	bytes_at = (GDExtensionInterfacePackedByteArrayOperatorIndex)get("packed_byte_array_operator_index");
	construct = (GDExtensionInterfaceClassdbConstructObject2)get("classdb_construct_object2");
	set_instance = (GDExtensionInterfaceObjectSetInstance)get("object_set_instance");
	register_class = (GDExtensionInterfaceClassdbRegisterExtensionClass4)get("classdb_register_extension_class4");
	register_method = (GDExtensionInterfaceClassdbRegisterExtensionClassMethod)get("classdb_register_extension_class_method");
	unregister_class = (GDExtensionInterfaceClassdbUnregisterExtensionClass)get("classdb_unregister_extension_class");
	auto from = (GDExtensionInterfaceGetVariantFromTypeConstructor)get("get_variant_from_type_constructor");
	auto to = (GDExtensionInterfaceGetVariantToTypeConstructor)get("get_variant_to_type_constructor");
	auto constructor = (GDExtensionInterfaceVariantGetPtrConstructor)get("variant_get_ptr_constructor");
	auto destructor = (GDExtensionInterfaceVariantGetPtrDestructor)get("variant_get_ptr_destructor");
	auto method = (GDExtensionInterfaceVariantGetPtrBuiltinMethod)get("variant_get_ptr_builtin_method");
	if (!string_new || !register_class || !construct || !from || !to || !constructor || !destructor || !method) {
		return false;
	}
	variant_from_string = from(GDEXTENSION_VARIANT_TYPE_STRING);
	variant_from_bytes = from(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY);
	string_from_variant = to(GDEXTENSION_VARIANT_TYPE_STRING);
	bytes_new = constructor(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, 0);
	string_empty = constructor(GDEXTENSION_VARIANT_TYPE_STRING, 0);
	string_free = destructor(GDEXTENSION_VARIANT_TYPE_STRING);
	bytes_free = destructor(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY);
	name_free = destructor(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
	Name resize("resize");
	bytes_resize = method(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, resize.data, 848867239);
	init->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
	init->initialize = start;
	init->deinitialize = finish;
	return true;
}
