#include <wups.h>

extern "C" void NimMain(void);
extern "C" void klink_initialize(void);
extern "C" void klink_deinitialize(void);
extern "C" void klink_application_start(void);
extern "C" void klink_application_ends(void);

WUPS_PLUGIN_NAME("klink");
WUPS_PLUGIN_DESCRIPTION("yap");
WUPS_PLUGIN_VERSION("0.1.0");
WUPS_PLUGIN_AUTHOR("Mystiko Team");
WUPS_PLUGIN_LICENSE("PolyForm-Shield-1.0.0");

INITIALIZE_PLUGIN() {
	NimMain();
	klink_initialize();
}

DEINITIALIZE_PLUGIN() {
	klink_deinitialize();
}

ON_APPLICATION_START() {
	klink_application_start();
}

ON_APPLICATION_ENDS() {
	klink_application_ends();
}