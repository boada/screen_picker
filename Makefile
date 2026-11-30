APP_NAME := ScreenPicker
APP_BUNDLE := .build/$(APP_NAME).app
RELEASE_BINARY := .build/release/$(APP_NAME)
SWIFT_BUILD_FLAGS ?= --build-system=native

.PHONY: app build run test clean

app:
	swift build $(SWIFT_BUILD_FLAGS) -c release
	rm -rf "$(APP_BUNDLE)"
	mkdir -p "$(APP_BUNDLE)/Contents/MacOS" "$(APP_BUNDLE)/Contents/Resources"
	cp "$(RELEASE_BINARY)" "$(APP_BUNDLE)/Contents/MacOS/$(APP_NAME)"
	cp Resources/Info.plist "$(APP_BUNDLE)/Contents/Info.plist"
	codesign --force --deep --sign - "$(APP_BUNDLE)"

build:
	swift build $(SWIFT_BUILD_FLAGS)

run: app
	open "$(APP_BUNDLE)"

test:
	swift test $(SWIFT_BUILD_FLAGS)

clean:
	swift package clean
	rm -rf "$(APP_BUNDLE)"
