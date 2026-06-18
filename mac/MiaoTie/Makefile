APP_NAME = 妙贴
SCHEME = MiaoTie
PROJECT = $(SCHEME).xcodeproj
DERIVED = $$HOME/Library/Developer/Xcode/DerivedData/$(APP_NAME)-*/Build/Products
PRODUCT_NAME = 妙贴

.PHONY: all build run debug clean install dmg

.PHONY: all build run debug clean install

all: build

build:
	@echo "🔨 Building 妙贴..."
	xcodebuild -project $(PROJECT) -scheme $(SCHEME) -configuration Release -derivedDataPath .build build 2>/dev/null
	@echo "📦 App at: $$(find .build/Build/Products/Release -name '$(APP_NAME).app' -type d 2>/dev/null || echo 'not found')"
	@echo ""
	@echo "💡 open \".build/Build/Products/Release/$(APP_NAME).app\" or use: make run"

debug:
	@echo "🔨 Building 妙贴 (Debug)..."
	xcodebuild -project $(PROJECT) -scheme $(SCHEME) -configuration Debug -derivedDataPath .build build 2>/dev/null
	@echo "📦 App at: $$(find .build/Build/Products/Debug -name '$(APP_NAME).app' -type d 2>/dev/null)"

run: build
	@APP_PATH="$$(find .build/Build/Products/Release -name '$(APP_NAME).app' -type d 2>/dev/null)"; \
	if [ -d "$$APP_PATH" ]; then \
		open "$$APP_PATH"; \
		echo "🚀 妙贴已启动！"; \
	else \
		echo "❌ App not found. Try: make build"; \
	fi

install: build
	@echo "📦 Moving to /Applications..."
	@APP_PATH="$$(find .build/Build/Products/Release -name '$(APP_NAME).app' -type d 2>/dev/null)"; \
	if [ -d "$$APP_PATH" ]; then \
		rm -rf "/Applications/$(APP_NAME).app"; \
		cp -R "$$APP_PATH" "/Applications/"; \
		xattr -dr com.apple.quarantine "/Applications/$(APP_NAME).app" 2>/dev/null || true; \
		echo "✅ 已安装到 /Applications/$(APP_NAME).app"; \
		echo "   现在启动 App 后，系统设置 → 辅助功能 中应出现 妙贴"; \
	else \
		echo "❌ Build failed. Run: make build"; \
	fi

lint:
	@if command -v swiftlint >/dev/null 2>&1; then \
		swiftlint lint --quiet; \
	else \
		echo "⚠️  SwiftLint not installed. Run: brew install swiftlint"; \
	fi

lint-fix:
	@if command -v swiftlint >/dev/null 2>&1; then \
		swiftlint --fix --format; \
	else \
		echo "⚠️  SwiftLint not installed. Run: brew install swiftlint"; \
	fi

dmg: build
	@echo "📦 Creating DMG..."
	@APP_SRC="$$(find .build/Build/Products/Release -name '$(PRODUCT_NAME).app' -type d 2>/dev/null)"; \
	if [ ! -d "$$APP_SRC" ]; then \
		echo "❌ App not found. Run: make build"; exit 1; \
	fi; \
	STAGING=$$(mktemp -d /tmp/miaotie_dmg.XXXXXX); \
	cp -R "$$APP_SRC" "$$STAGING/"; \
	ln -s /Applications "$$STAGING/Applications"; \
	hdiutil create -volname "$(PRODUCT_NAME)" \
		-srcfolder "$$STAGING" -ov -format UDZO \
		"$(PRODUCT_NAME).dmg"; \
	rm -rf "$$STAGING"; \
	echo "✅ DMG created: $(PRODUCT_NAME).dmg"

clean:
	rm -rf .build
	rm -rf $(PRODUCT_NAME).dmg
	rm -rf ~/Library/Developer/Xcode/DerivedData/$(APP_NAME)-*
