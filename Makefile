SHELL := /bin/bash
SWIFTC := xcrun swiftc
FLAGS := -swift-version 5 -module-cache-path "$(CURDIR)/work/cache"
SOURCES := $(sort $(wildcard Sources/*.swift))
APP := outputs/WindowsNotepadForMac.app
BIN := $(APP)/Contents/MacOS/WindowsNotepadForMac

.PHONY: all app test run verify
all: app

work/icon: Tools/Icon.swift
	mkdir -p work/cache
	$(SWIFTC) $(FLAGS) $< -o $@

work/WindowsNotepadForMac.icns: work/icon
	./work/icon $@

work/arm64 work/x86_64: $(SOURCES)
	mkdir -p work/cache
	$(SWIFTC) $(FLAGS) -O -whole-module-optimization -target $(notdir $@)-apple-macosx13.0 $(SOURCES) -o $@

$(BIN): work/arm64 work/x86_64 work/WindowsNotepadForMac.icns Resources/Info.plist $(wildcard Resources/*.lproj/*.strings) LICENSE
	mkdir -p $(APP)/Contents/{MacOS,Resources}
	cp Resources/Info.plist $(APP)/Contents/
	cp work/WindowsNotepadForMac.icns LICENSE $(APP)/Contents/Resources/
	cp -R Resources/*.lproj $(APP)/Contents/Resources/
	xcrun lipo -create work/arm64 work/x86_64 -output $@
	codesign --force --sign - --timestamp=none $(APP)
app: $(BIN)
verify: app
	plutil -lint $(APP)/Contents/Info.plist
	codesign --verify --strict --verbose=2 $(APP)
	xcrun lipo -archs $(BIN)

run: app
	open $(APP)

test:
	mkdir -p work/cache
	$(SWIFTC) $(FLAGS) -D CHECK $(SOURCES) Tests/Checks.swift -o work/check
	./work/check
