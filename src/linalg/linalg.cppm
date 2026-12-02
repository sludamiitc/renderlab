module;

#include <cstdint>

export module linalg;

export using u8 = std::uint8_t;
export using u16 = std::uint16_t;
export using u32 = std::uint32_t;
export using u64 = std::uint64_t;

export template<typename T, u8 N>
struct Vector {
	T v[N] = {};

	friend Vector operator+(const Vector& a, const Vector& b) {
		Vector r = {};
		for (u8 i = 0; i < N; i++) r.v[i] = a.v[i] + b.v[i];
		return r;
	}

	friend Vector operator-(const Vector& a, const Vector& b) {
		Vector r = {};
		for (u8 i = 0; i < N; i++) r.v[i] = a.v[i] - b.v[i];
		return r;
	}

	friend Vector operator*(const Vector& a, const Vector& b) {
		Vector r = {};
		for (u8 i = 0; i < N; i++) r.v[i] = a.v[i] * b.v[i];
		return r;
	}

	friend Vector operator/(const Vector& a, const Vector& b) {
		Vector r = {};
		for (u8 i = 0; i < N; i++) r.v[i] = a.v[i] / b.v[i];
		return r;
	}

	friend Vector operator*(const Vector& a, T s) {
		Vector r = {};
		for (u8 i = 0; i < N; i++) r.v[i] = a.v[i] * s;
		return r;
	}

	friend Vector operator*(T s, const Vector& a) {
		return a * s;
	}

	friend Vector operator/(const Vector& a, T s) {
		Vector r = {};
		for (u8 i = 0; i < N; i++) r.v[i] = a.v[i] / s;
		return r;
	}
};

export template<typename T, u8 R, u8 C>
struct Matrix {
	T m[C][R] = {};

	friend Matrix operator+(const Matrix& a, const Matrix& b) {
		Matrix r = {};
		for (u8 row = 0; row < R; row++)
			for (u8 col = 0; col < C; col++)
				r.m[col][row] = a.m[col][row] + b.m[col][row];
		return r;
	}

	friend Matrix operator-(const Matrix& a, const Matrix& b) {
		Matrix r = {};
		for (u8 row = 0; row < R; row++)
			for (u8 col = 0; col < C; col++)
				r.m[col][row] = a.m[col][row] - b.m[col][row];
		return r;
	}

	friend Matrix operator*(const Matrix& a, T s) {
		Matrix r = {};
		for (u8 row = 0; row < R; row++)
			for (u8 col = 0; col < C; col++)
				r.m[col][row] = a.m[col][row] * s;
		return r;
	}

	friend Matrix operator*(T s, const Matrix& a) {
		return a * s;
	}

	friend Matrix operator/(const Matrix& a, T s) {
		Matrix r = {};
		for (u8 row = 0; row < R; row++)
			for (u8 col = 0; col < C; col++)
				r.m[col][row] = a.m[col][row] / s;
		return r;
	}

	template<u8 K>
	friend Matrix<T,R,K> operator*(const Matrix& a, const Matrix<T,C,K>& b) {
		Matrix<T,R,K> r = {};
		for (u8 row = 0; row < R; row++)
			for (u8 col = 0; col < K; col++)
				for (u8 k = 0; k < C; k++)
					r.m[col][row] += a.m[k][row] * b.m[col][k];
		return r;
	}

	friend Vector<T,R> operator*(const Matrix& a, const Vector<T,C>& b) {
		Vector<T,R> r = {};
		for (u8 row = 0; row < R; row++)
			for (u8 col = 0; col < C; col++)
				r.v[row] += a.m[col][row] * b.v[col];
		return r;
	}
};

export using Transform = Matrix<float, 4, 4>;


