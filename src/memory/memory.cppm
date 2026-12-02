module;

#include<cstdint>
#include<utility>

module memory;

using u8 = std::uint8_t;

template<typename T>
struct Slice {
	T* data;
	size_t len;
	
};
