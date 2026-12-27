/*
 * Copyright (C) 2026 Cristian Magherusan-Stanciu
 *
 * Licensed under the MIT license, the same as the rest of this project.
 */
// The standard descriptors that a caller of NSTask does not set are those of the parent (NSTask reference).
// CFLAGS: -framework Foundation

#import <Foundation/Foundation.h>
#include <fcntl.h>
#include <stdio.h>
#include <unistd.h>

static int failures;

static void expect(BOOL ok, const char *what)
{
	fprintf(stdout, "%s %s\n", ok ? "PASS" : "FAIL", what);
	if (!ok)
		failures++;
}

static int scratch(const char *text)
{
	char path[] = "/tmp/nstask-inherited.XXXXXX";
	int fd = mkstemp(path);
	unlink(path);
	write(fd, text, strlen(text));
	lseek(fd, 0, SEEK_SET);
	return fd;
}

static BOOL holds(int fd, const char *text)
{
	char buffer[64] = "";
	pread(fd, buffer, sizeof(buffer) - 1, 0);
	return strcmp(buffer, text) == 0;
}

// Runs the script while the descriptors of this process are the given ones; -1 is a closed one.
static int run(NSString *script, const int fds[3], NSPipe *output)
{
	int saved[3], status = -1;
	fflush(stdout);
	for (int i = 0; i < 3; i++) {
		saved[i] = fcntl(i, F_DUPFD_CLOEXEC, 10);
		if (fds[i] == -1)
			close(i);
		else
			dup2(fds[i], i);
	}
	NSTask *task = [[[NSTask alloc] init] autorelease];
	[task setLaunchPath:@"/bin/sh"];
	[task setArguments:[NSArray arrayWithObjects:@"-c", script, nil]];
	if (output != nil)
		[task setStandardOutput:output];
	@try {
		[task launch];
		[task waitUntilExit];
		status = [task terminationStatus];
	} @catch (NSException *exception) {
		status = -2;
	}
	for (int i = 0; i < 3; i++) {
		dup2(saved[i], i);
		close(saved[i]);
	}
	return status;
}

int main(void)
{
	@autoreleasepool {
		NSString *script = @"read line; echo out $line; echo err >&2";
		int fds[3] = {scratch("in\n"), scratch(""), scratch("")};
		expect(run(script, fds, nil) == 0, "a task without descriptors of its own runs");
		expect(holds(fds[1], "out in\n"), "it has the parent's standard input and output");
		expect(holds(fds[2], "err\n"), "and its standard error");

		int others[3] = {scratch("in\n"), scratch(""), scratch("")};
		NSPipe *pipe = [NSPipe pipe];
		expect(run(script, others, pipe) == 0, "a task with an output of its own runs");
		NSData *data = [[pipe fileHandleForReading] readDataToEndOfFile];
		expect([data isEqual:[NSData dataWithBytes:"out in\n" length:7]] && holds(others[1], ""), "it writes there");
		expect(holds(others[2], "err\n"), "and has the other descriptors of the parent");

		int closed[3] = {-1, -1, -1};
		expect(run(@"exit 3", closed, nil) == 3, "a parent without descriptors can start a task");
	}
	printf("%s\n", failures ? "FAIL" : "PASS");
	return failures ? 1 : 0;
}
