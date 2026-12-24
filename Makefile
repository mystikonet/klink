.SUFFIXES:

ifeq ($(strip $(DEVKITPRO)),)
$(error "Please set DEVKITPRO in your environment")
endif

TOPDIR ?= $(CURDIR)
include $(DEVKITPRO)/wups/share/wups_rules

TARGET   := klink
BUILD    := build
SOURCES  := src/wiiu build/nimcache
DATA     :=
NIM_ROOT ?= /opt/nim
NIM      ?= $(NIM_ROOT)/bin/nim
INCLUDES := src/wiiu
WUT_ROOT := $(DEVKITPRO)/wut
WUMS_ROOT := $(DEVKITPRO)/wums
NIM_SOURCE := src/wiiu/plugin.nim
klink_discovery_domain ?= $(shell sed -n 's/^[[:space:]]*klink_discovery_domain[[:space:]]*=[[:space:]]*//p' .env 2>/dev/null | tail -n 1)
KLINK_DISCOVERY_HOST := $(patsubst %/,%,$(patsubst http://%,%,$(patsubst https://%,%,$(klink_discovery_domain))))
KLINK_DISCOVERY_SCHEME := $(if $(filter http://%,$(klink_discovery_domain)),http,https)
NIM_FLAGS  := --cpu:powerpc --os:any --mm:arc -d:useMalloc -d:noSignalHandler \
              -d:DiscoveryHost=$(KLINK_DISCOVERY_HOST) -d:DiscoveryScheme=$(KLINK_DISCOVERY_SCHEME) \
              --compileOnly --noMain

CFLAGS   := -g -Wall -O2 -ffunction-sections $(MACHDEP)
CFLAGS   += $(INCLUDE) -D__WIIU__ -D__WUT__ -D__WUPS__
CXXFLAGS := $(CFLAGS) -std=c++20
ASFLAGS  := -g $(ARCH)
LDFLAGS  = -g $(ARCH) $(RPXSPECS) -Wl,-Map,$(notdir $*.map) \
		   -T$(WUMS_ROOT)/share/libkernel.ld $(WUPSSPECS) \
		   -Wl,--ignore-unresolved-symbol,__init_wut_stdcpp \
		   -Wl,--ignore-unresolved-symbol,__fini_wut_stdcpp
LIBS     := -lwups -lfunctionpatcher -lnotifications -lkernel -lmocha -lwut
LIBDIRS  := $(PORTLIBS) $(WUPS_ROOT) $(WUMS_ROOT) $(WUT_ROOT) $(WUT_ROOT)/usr

ifeq ($(DEBUG),1)
CXXFLAGS += -DDEBUG -g
CFLAGS   += -DDEBUG -g
endif

ifeq ($(DEBUG),VERBOSE)
CXXFLAGS += -DDEBUG -DVERBOSE_DEBUG -g
CFLAGS   += -DDEBUG -DVERBOSE_DEBUG -g
endif

ifneq ($(BUILD),$(notdir $(CURDIR)))

export OUTPUT   := $(CURDIR)/$(TARGET)
export TOPDIR   := $(CURDIR)
export VPATH    := $(foreach dir,$(SOURCES),$(TOPDIR)/$(dir)) \
				   $(foreach dir,$(DATA),$(TOPDIR)/$(dir))
export DEPSDIR  := $(CURDIR)/$(BUILD)

CFILES   := $(foreach dir,$(SOURCES),$(notdir $(wildcard $(TOPDIR)/$(dir)/*.c)))
CPPFILES := $(foreach dir,$(SOURCES),$(notdir $(wildcard $(TOPDIR)/$(dir)/*.cpp)))
SFILES   := $(foreach dir,$(SOURCES),$(notdir $(wildcard $(TOPDIR)/$(dir)/*.s)))
BINFILES := $(foreach dir,$(DATA),$(notdir $(wildcard $(TOPDIR)/$(dir)/*.*)))

ifeq ($(strip $(CPPFILES)),)
export LD := $(CC)
else
export LD := $(CXX)
endif

export OFILES_BIN := $(addsuffix .o,$(BINFILES))
export OFILES_SRC := $(CPPFILES:.cpp=.o) $(CFILES:.c=.o) $(SFILES:.s=.o)
export OFILES     := $(OFILES_BIN) $(OFILES_SRC)
export HFILES_BIN := $(addsuffix .h,$(subst .,_,$(BINFILES)))
export INCLUDE    := $(foreach dir,$(INCLUDES),-I$(TOPDIR)/$(dir)) \
                     $(foreach dir,$(LIBDIRS),-I$(dir)/include) \
					 -I$(TOPDIR)/$(BUILD) -I$(NIM_ROOT)/lib
export LIBPATHS   := $(foreach dir,$(LIBDIRS),-L$(dir)/lib)

.PHONY: all nim $(BUILD) clean

all: $(BUILD)

nim: $(NIM_SOURCE) data/ca.pem
	@test -n "$(klink_discovery_domain)" || { echo "Please set klink_discovery_domain in .env or the environment"; exit 1; }
	@mkdir -p $(BUILD)/nimcache
	$(NIM) c -d:release $(NIM_FLAGS) --nimcache:$(CURDIR)/$(BUILD)/nimcache $(NIM_SOURCE)

$(BUILD): nim
	@$(MAKE) --no-print-directory -C $(BUILD) -f $(CURDIR)/Makefile

clean:
	@echo clean ...
	@rm -rf $(BUILD) $(TARGET).wps $(TARGET).elf $(TARGET).map

else

.PHONY: all

CFILES   := $(foreach dir,$(SOURCES),$(notdir $(wildcard $(TOPDIR)/$(dir)/*.c)))
CPPFILES := $(foreach dir,$(SOURCES),$(notdir $(wildcard $(TOPDIR)/$(dir)/*.cpp)))
SFILES   := $(foreach dir,$(SOURCES),$(notdir $(wildcard $(TOPDIR)/$(dir)/*.s)))
BINFILES := $(foreach dir,$(DATA),$(notdir $(wildcard $(TOPDIR)/$(dir)/*.*)))

export OFILES_BIN := $(addsuffix .o,$(BINFILES))
export OFILES_SRC := $(CPPFILES:.cpp=.o) $(CFILES:.c=.o) $(SFILES:.s=.o)
export OFILES     := $(OFILES_BIN) $(OFILES_SRC)
export HFILES_BIN := $(addsuffix .h,$(subst .,_,$(BINFILES)))

DEPENDS := $(OFILES:.o=.d)

all: $(OUTPUT).wps

$(OUTPUT).wps: $(OUTPUT).elf
$(OUTPUT).elf: $(OFILES)

$(OFILES_SRC): $(HFILES_BIN)

-include $(DEPENDS)

endif