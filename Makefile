APP = .build/Orbit.app
SWIFT = xcrun swiftc -target arm64-apple-macosx15.0 -module-cache-path .build/cache
SOURCES = Sources/Orbit.swift Sources/Remote.swift Sources/Local.swift Sources/Wake.swift Sources/WakePanel.swift

.PHONY: build test
build:
	mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	cp Resources/Info.plist $(APP)/Contents/
	cp Resources/Orbit.icns $(APP)/Contents/Resources/
	$(SWIFT) $(SOURCES) -o $(APP)/Contents/MacOS/Orbit
	codesign --force --sign - $(APP)
	codesign --verify --strict $(APP)

test:
	mkdir -p .build
	$(SWIFT) -D CHECK $(SOURCES) Tests/Check.swift -o .build/check
	.build/check
