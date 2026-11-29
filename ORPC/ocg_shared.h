#ifndef OCG_SHARED_H
#define OCG_SHARED_H

#include <stddef.h>
#include <stdint.h>

#ifdef _WIN32
#define OCG_SHARED_EXPORT __declspec(dllexport)
#else
#define OCG_SHARED_EXPORT __attribute__((visibility("default")))
#endif

#define OCG_SHARED_ABI UINT32_C(1)

typedef void (*ocg_shared_proc)(void);

typedef struct {
    const char *name;
    ocg_shared_proc run;
} ocg_shared_command;

typedef struct {
    uint32_t abi;
    const char *name;
    ocg_shared_proc init;
    size_t command_count;
    const ocg_shared_command *commands;
} ocg_shared_module;

typedef const ocg_shared_module *(*ocg_shared_entry)(void);

#endif
