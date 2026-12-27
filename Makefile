APP_NAME := IllBeBack
DERIVED_DATA := build/DerivedData
PRODUCT := $(DERIVED_DATA)/Build/Products/Release/$(APP_NAME).app
INSTALL_DIR ?= /Applications
VERSION ?= $(shell git describe --tags --abbrev=0 2>/dev/null | sed 's/^v//')
ARCHIVE := build/IllBeBack-$(VERSION).zip

BUILD_NUMBER := $(shell git rev-list --count HEAD 2>/dev/null)
XCODEBUILD_FLAGS := $(if $(VERSION),MARKETING_VERSION=$(VERSION)) $(if $(BUILD_NUMBER),CURRENT_PROJECT_VERSION=$(BUILD_NUMBER))

.PHONY: all generate build install package test clean

all: build

generate:
	xcodegen generate

build: generate
	xcodebuild -project IllBeBack.xcodeproj -scheme IllBeBack \
		-configuration Release -derivedDataPath $(DERIVED_DATA) \
		ONLY_ACTIVE_ARCH=NO $(XCODEBUILD_FLAGS) build

install: build
	pkill -x "$(APP_NAME)" || true
	rm -rf "$(INSTALL_DIR)/$(APP_NAME).app"
	cp -R "$(PRODUCT)" "$(INSTALL_DIR)/"
	open "$(INSTALL_DIR)/$(APP_NAME).app"

package: build
	ditto -c -k --keepParent "$(PRODUCT)" "$(ARCHIVE)"
	shasum -a 256 "$(ARCHIVE)"

test:
	swift test --package-path Packages/IllBeBackKit

clean:
	rm -rf build IllBeBack.xcodeproj
