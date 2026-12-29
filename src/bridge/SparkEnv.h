#pragma once

#include <cstdint>

namespace spark::env {

void register_spark_env(void *L, uintptr_t aslrSlide);

} // namespace spark::env
