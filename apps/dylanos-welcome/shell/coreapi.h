#pragma once
// Puerta C del núcleo Rust (core/src/lib.rs).
extern "C" {
char *dw_call(const char *name, const char *arg);
void dw_free(char *p);
}
