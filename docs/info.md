## How it works

QKCPU is an 8-bit CPU with a custom instruction set. It uses a Harvard architecture, with separate program RAM and data RAM, and it has GPIO for inputs and outputs and PWM on the bidirectional pins. The design is clocked at 15 MHz.

### Memory

The chip has two GF180MCU 128x8 SRAM macros, one for program and one for data. Each macro is 431.86 x 268.88 µm, and they sit side by side. Keeping program and data apart means an instruction fetch and a data access do not compete for one memory.

The SRAM integration is based on a template made by opilitethesmartdev: https://github.com/opilitethesmartdev/ttgf-verilog-sram

### Core blocks

The design is built from these blocks:

- **ALU:** performs the arithmetic and logic operations on two 8-bit inputs, selected by a 4-bit opcode.
- **Register bank:** four 8-bit registers, A, B, R and TMP. A and B are used most in processing, and R and TMP are spares.
- **Program counter:** 6 bits wide, so it addresses 64 instructions. It increments each cycle and can be loaded with a jump address. It resets when `rst_n` is low.
- **Instruction decoder:** sends each decoded instruction to the right unit. Arithmetic goes to the ALU, loads and stores go to RAM, and jumps go to the program counter.
- **Control unit:** a finite state machine with five states: FETCH, DECODE, EXECUTE, WRITEBACK and HALTED.
- **Core:** the top-level file that instantiates and connects all of the blocks above.
- **GPIO and PWM:** one block per pin, described below.

### Control states

| State | What the CPU does |
|---|---|
| FETCH | Reads the next instruction from program RAM. |
| DECODE | Looks at the opcode and decides what the instruction needs. |
| EXECUTE | Performs the action. |
| WRITEBACK | Loads or moves values into registers. |
| HALTED | Stops. The CPU does nothing until it is reset. |

### QKCPU ISA v2

QKCPU ISA v2 has 21 instructions. Each instruction is encoded with a 4-bit opcode, so some instructions share an opcode and are told apart by their other fields.

The ALU takes its operation from the 4-bit opcode, in this order: ADD, SUB, AND, OR, XOR, NOT, SHL, SHR. An unassigned ALU opcode falls back to ADD.

The instructions are grouped as follows:

- **Immediate and data movement:** LDI, MOV, LOAD, STORE
- **Arithmetic and logic:** ADD, SUB, AND, OR, XOR, NOT, SHL, SHR
- **Branches and calls:** JMP, JZ, JNZ, CALL, RET
- **I/O and control:** IN, OUT, NOP, HALT

### Modes

`ui[7]` selects the mode:

- **Load mode (`ui[7]` = 1):** a loader writes a program into program RAM. The address is on `ui[6:0]` and the data on `uio[7:0]`.
- **Run mode (`ui[7]` = 0):** the CPU runs the loaded program.

When the CPU is halted, `uo[7:0]` shows the register contents, which helps with debugging.

### GPIO and PWM

The eight `ui` pins are inputs. The eight `uo` pins are outputs. The eight `uio` pins are shared:

- In **load mode**, they carry the program data.
- In **run mode**, they can be set as inputs or outputs through memory-mapped I/O (MMIO), and any output can be set to PWM.

MMIO works through memory addresses. Writing to addresses `0x60`–`0x67` sets the direction of each pin. Reading `0x78` returns the raw value of all eight pins. PWM duty cycles are set at `0x70`–`0x77`, and the PWM period at `0x79`.

## How to test

I've written two example programs to test my cpu. The programs are written in the assembly for my own ISA.

Program 1 runs almost all instructions without doing anything useful. It covers math and logic, memory, branching and basic IO. It was a good test to see if the cpu did what I wanted it to do.

Program 2 is more specific. It tests the MMIO and PWM. It starts by setting five of the bidirectional pins to PWM output, each on a different duty cycle (approx. 0%, 25%, 50%, 75% and 100%). Then it sets one pin to an output and drives it high, and another to an output driven low. After that it sets one pin to an input and reads it back. The MMIO listens for specific memory addresses, so IO is controlled through memory.

To run the tests yourself, run `simulation.v` from the `test` directory of the source repository: https://github.com/qkingsoftware/qkcpu

For the full write-up, see https://qkingsoftware.xyz/blog/qkcpu.

## External hardware

No external hardware is required.
