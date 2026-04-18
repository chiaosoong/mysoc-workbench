CROSS := riscv64-unknown-elf-
CC := $(CROSS)gcc
OBJDUMP := $(CROSS)objdump
READELF := $(CROSS)readelf
OBJCOPY := $(CROSS)objcopy

CFLAGS := -march=rv32i -mabi=ilp32\
  -nostdlib -nostartfiles -ffreestanding \
  -Os

LDFLAGS := -T link.ld

ELF := boot.elf
DUMP := boot.dump
BIN := boot.bin
MEM := boot.mem
SECT := boot.sections

SRC := start.S boot.c

.PHONY: all clean

all: $(ELF) $(DUMP) $(SECT) $(BIN) $(MEM)

$(ELF): $(SRC) link.ld
	$(CC) $(CFLAGS) $(LDFLAGS) $(SRC) -o $(ELF)

$(DUMP): $(ELF)
	$(OBJDUMP) -d $(ELF) >$(DUMP)

$(SECT): $(ELF)
	$(READELF) -S $(ELF) >$(SECT)

$(BIN): $(ELF)
	$(OBJCOPY) -O binary $(ELF) $(BIN)

$(MEM): $(BIN) bin2mem.py
	python3 bin2mem.py

clean:
	rm -f $(ELF) $(DUMP) $(SECT) $(BIN) $(MEM)
