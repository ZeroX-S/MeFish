QT56 ?= /qt56/usr
MOC := LD_LIBRARY_PATH=$(QT56)/lib64 $(QT56)/lib64/qt5/bin/moc
CXX ?= g++

QT_INC := -I$(QT56)/include/qt5 \
          -I$(QT56)/include/qt5/QtCore \
          -I$(QT56)/include/qt5/QtGui \
          -I$(QT56)/include/qt5/QtNetwork \
          -I$(QT56)/include/qt5/QtQml \
          -I$(QT56)/include/qt5/QtQuick

DBUS_CFLAGS := $(shell pkg-config --cflags dbus-1)
DBUS_LIBS   := $(shell pkg-config --libs dbus-1)

CXXFLAGS := -O2 -std=gnu++14 -fPIC -Wall -Wextra -Wno-unused-parameter -Wno-deprecated-copy -Wno-class-memaccess \
            -DQT_NO_DEBUG -DQT_CORE_LIB -DQT_GUI_LIB -DQT_NETWORK_LIB -DQT_QML_LIB -DQT_QUICK_LIB \
            $(QT_INC) $(DBUS_CFLAGS)

QT_LIBS := -L$(QT56)/lib64 -Wl,-rpath-link,$(QT56)/lib64 -Wl,--allow-shlib-undefined -Wl,--as-needed \
           -lQt5Quick -lQt5Qml -lQt5Network -lQt5Gui -lQt5Core $(DBUS_LIBS) -lpthread

BUILD_DIR := build/obj

CORE_HDRS := src/core/mefish_config.h \
             src/core/mefish_apps.h \
             src/core/mefish_sys.h \
             src/core/mefish_weather.h \
             src/core/mefish_feed.h

CORE_SRCS := src/core/mefish_config.cpp \
             src/core/mefish_apps.cpp \
             src/core/mefish_sys.cpp \
             src/core/mefish_weather.cpp \
             src/core/mefish_feed.cpp

CORE_MOCS := $(patsubst src/core/%.h,$(BUILD_DIR)/moc_%.cpp,$(CORE_HDRS))
CORE_OBJS := $(patsubst src/core/%.cpp,$(BUILD_DIR)/%.o,$(CORE_SRCS)) \
             $(patsubst $(BUILD_DIR)/%.cpp,$(BUILD_DIR)/%.o,$(CORE_MOCS))

PLUGIN_MOC := $(BUILD_DIR)/moc_mefish_plugin.cpp
PLUGIN_OBJS := $(BUILD_DIR)/mefish_plugin.o $(BUILD_DIR)/moc_mefish_plugin.o
APP_OBJS := $(BUILD_DIR)/main.o

TARGET_PLUGIN := build/libmefishplugin.so
TARGET_APP := build/harbour-mefish

all: $(TARGET_PLUGIN) $(TARGET_APP)

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

$(BUILD_DIR)/moc_%.cpp: src/core/%.h | $(BUILD_DIR)
	$(MOC) $(QT_INC) $< -o $@

$(BUILD_DIR)/moc_mefish_plugin.cpp: src/plugin/mefish_plugin.h | $(BUILD_DIR)
	$(MOC) $(QT_INC) $< -o $@

$(BUILD_DIR)/%.o: src/core/%.cpp | $(BUILD_DIR)
	$(CXX) $(CXXFLAGS) -c $< -o $@

$(BUILD_DIR)/%.o: $(BUILD_DIR)/%.cpp | $(BUILD_DIR)
	$(CXX) $(CXXFLAGS) -c $< -o $@

$(BUILD_DIR)/mefish_plugin.o: src/plugin/mefish_plugin.cpp | $(BUILD_DIR)
	$(CXX) $(CXXFLAGS) -c $< -o $@

$(BUILD_DIR)/main.o: src/app/main.cpp | $(BUILD_DIR)
	$(CXX) $(CXXFLAGS) -c $< -o $@

$(TARGET_PLUGIN): $(CORE_OBJS) $(PLUGIN_OBJS)
	$(CXX) -shared -o $@ $^ $(QT_LIBS)

$(TARGET_APP): $(APP_OBJS)
	$(CXX) -o $@ $^ $(QT_LIBS)

clean:
	rm -rf build

.PHONY: all clean
