TARGET      := libPreviewDarkPDF.dylib
SRC         := PreviewDarkPDF.m
TWEAKS_DIR  := /var/ammonia/core/tweaks
UNAME_M     := $(shell uname -m)

ifeq ($(UNAME_M),arm64)
	ARCH_FLAGS := -arch arm64 -arch arm64e
else
	ARCH_FLAGS := -arch x86_64
endif

FRAMEWORKS  := -framework Cocoa -framework Quartz -framework CoreImage

.PHONY: all build install uninstall clean

all: build

build: $(TARGET)

$(TARGET): $(SRC)
	clang -shared -fobjc-arc $(ARCH_FLAGS) $(FRAMEWORKS) $(SRC) -o $(TARGET)
	codesign -f -s - $(TARGET)

install: build
	sudo mkdir -p $(TWEAKS_DIR)
	sudo cp $(TARGET) $(TWEAKS_DIR)/
	sudo cp $(TARGET).whitelist $(TWEAKS_DIR)/
	sudo cp $(TARGET).blacklist $(TWEAKS_DIR)/
	sudo chmod 755 $(TWEAKS_DIR)/$(TARGET)
	sudo chmod 644 $(TWEAKS_DIR)/$(TARGET).whitelist $(TWEAKS_DIR)/$(TARGET).blacklist
	-killall Preview 2>/dev/null || true
	@echo "Installed to $(TWEAKS_DIR). Reopen Preview.app to use Dark Mode for PDF."

uninstall:
	sudo rm -f $(TWEAKS_DIR)/$(TARGET) $(TWEAKS_DIR)/$(TARGET).whitelist $(TWEAKS_DIR)/$(TARGET).blacklist
	-killall Preview 2>/dev/null || true
	@echo "Uninstalled $(TARGET) from $(TWEAKS_DIR)."

clean:
	rm -f $(TARGET)
