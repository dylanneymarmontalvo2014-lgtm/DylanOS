#pragma once
// Puerta C del núcleo Rust (core/src/lib.rs).
extern "C" {
char *cc_call(const char *name, const char *arg);
void cc_free(char *p);
}
