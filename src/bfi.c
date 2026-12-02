#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define TAPE_SIZE 32768
#define MAX_OPS   65536

typedef struct {
	char op;
	int target; // matching bracket
} Instruction;

static unsigned char tape[TAPE_SIZE];
static Instruction code[MAX_OPS];
static int brackets[MAX_OPS]; // stack of open '['

static void fail(char reason) {
	putchar(reason);
	exit(EXIT_FAILURE);
}

static int compile(FILE *file) {
	int count = 0;
	int depth = 0;
	int c;

	while ((c = fgetc(file)) != EOF && c != '\0') {
		if (!strchr("+-<>.,[]", c))
			continue; // not a command

		if (count == MAX_OPS)
			fail('!');

		code[count].op = (char)c;

		if (c == '[') {
			brackets[depth++] = count;
		} else if (c == ']') {
			if (depth == 0)
				fail(']');
			int open = brackets[--depth];
			code[open].target = count;
			code[count].target = open;
		}
		count++;
	}

	if (depth != 0)
		fail('[');

	return count;
}

static unsigned char read_byte(void) {
	fflush(stdout); // show pending output before waiting
	int c = getchar();
	if (c == EOF || c == 4) return 0;
	if (c == '\r') return '\n';
	return (unsigned char)c;
}

static void run(int count) {
	unsigned char *cell = tape;

	for (int pc = 0; pc < count; pc++) {
		switch (code[pc].op) {
		case '+': ++*cell; break;
		case '-': --*cell; break;
		case '>': ++cell; break;
		case '<': --cell; break;
		case '.': putchar(*cell); break;
		case ',': *cell = read_byte(); break;
		case '[': if (*cell == 0) pc = code[pc].target; break;
		case ']': if (*cell != 0) pc = code[pc].target; break;
		}
	}
}

int main(int argc, char **argv) {
	if (argc != 2) {
		fprintf(stderr, "usage: %s program.bf\n", argv[0]);
		return EXIT_FAILURE;
	}

	FILE *file = fopen(argv[1], "rb");
	if (!file) {
		perror(argv[1]);
		return EXIT_FAILURE;
	}

	int count = compile(file);
	fclose(file);

	run(count);
	return EXIT_SUCCESS;
}
