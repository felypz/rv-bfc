NAME    ?= rv-bfc
BUILD   := build
CROSS   ?= riscv64-unknown-elf-
AS      := $(CROSS)as
LD      := $(CROSS)ld
OBJCOPY := $(CROSS)objcopy
OBJDUMP := $(CROSS)objdump
QEMU    ?= qemu-system-riscv32
ARCH    ?= rv32i
OBJ     := $(BUILD)/$(NAME).o
ELF     := $(BUILD)/$(NAME).elf
BIN     := $(BUILD)/$(NAME).bin
QFLAGS  := -M virt -display none -monitor none -serial stdio -bios $(BIN)
LOADER   = -device loader,file=$(SRC),addr=0x80200000,force-raw=on

.PHONY: all check-src run debug dump size clean
.DELETE_ON_ERROR:

all: $(BIN)

$(BUILD):
	mkdir -p $@

$(OBJ): src/$(NAME).s | $(BUILD)
	$(AS) -march=$(ARCH) -mabi=ilp32 $< -o $@

$(ELF): $(OBJ)
	$(LD) -m elf32lriscv --no-relax -e 0x80000000 -Ttext=0x80000000 $< -o $@

$(BIN): $(ELF)
	$(OBJCOPY) -O binary $< $@

check-src:
	@test -n "$(SRC)" || { echo "error: missing SRC=file.bf"; exit 1; }

run: check-src $(BIN) $(SRC)
	$(QEMU) $(QFLAGS) $(LOADER)

debug: check-src $(BIN) $(SRC)
	$(QEMU) $(QFLAGS) $(LOADER) -s -S

dump: $(ELF)
	$(OBJDUMP) -d -M no-aliases $<

size: $(BIN)
	@wc -c < $<

clean:
	rm -rf $(BUILD)
