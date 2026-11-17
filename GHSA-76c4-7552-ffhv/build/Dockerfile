FROM ubuntu@sha256:73b999393d07f2bf65a40373778a44dc9a6d54ad7718d29247d8ff9413c4d6a8

# Exact upstream Git commit archives, verified before extraction:
# 3.33.0 5a10d7b6b79a2fbc62e8eba77085cd356dc303a6
#         sha256 ef82e7ecc38226300cd0811723808e2d8981926732fe960b24ca02de35d39559
# 3.33.1 65bcca1913a28cbdd7eb913599f692bd2b707991
#         sha256 97771fc4b967b4262bbe690f9b666402ad4c717717527c006b4acea8e21fffb8
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    clang libclang-rt-18-dev cmake ninja-build build-essential binutils pkg-config \
    libssl-dev zlib1g-dev libicu-dev ca-certificates curl \
 && rm -rf /var/lib/apt/lists/*
COPY linked_list.c /case/linked_list.c
RUN set -eu; \
    for row in \
      '3.33.0 5a10d7b6b79a2fbc62e8eba77085cd356dc303a6 ef82e7ecc38226300cd0811723808e2d8981926732fe960b24ca02de35d39559' \
      '3.33.1 65bcca1913a28cbdd7eb913599f692bd2b707991 97771fc4b967b4262bbe690f9b666402ad4c717717527c006b4acea8e21fffb8'; do \
      set -- $row; ver=$1; commit=$2; digest=$3; \
      curl -fsSL --retry 3 "https://codeload.github.com/FreeRDP/FreeRDP/tar.gz/$commit" -o /tmp/source.tar.gz; \
      printf '%s  %s\n' "$digest" /tmp/source.tar.gz | sha256sum -c -; \
      mkdir -p "/src/$ver" "/opt/$ver"; \
      tar -xzf /tmp/source.tar.gz --strip-components=1 -C "/src/$ver"; \
      rm /tmp/source.tar.gz; \
      cmake -S "/src/$ver" -B "/opt/$ver/build" -G Ninja \
        -DCMAKE_BUILD_TYPE=Debug -DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++ \
        '-DCMAKE_C_FLAGS=-O1 -g -fsanitize=address -fno-omit-frame-pointer' \
        -DCMAKE_SHARED_LINKER_FLAGS=-fsanitize=address \
        -DWITH_CLIENT=OFF -DWITH_SERVER=OFF -DWITH_CHANNELS=OFF \
        -DWITH_FFMPEG=OFF -DWITH_SWSCALE=OFF -DWITH_UNICODE_BUILTIN=ON \
        -DWITH_CUPS=OFF -DWITH_PULSE=OFF -DWITH_ALSA=OFF -DWITH_OSS=OFF \
        -DWITH_X11=OFF -DWITH_FUSE=OFF -DWITH_OPUS=OFF -DWITH_GSSAPI=OFF \
        -DWITH_PCSC=OFF -DWITH_KRB5=OFF -DWITH_MBEDTLS=OFF -DBUILD_TESTING=OFF; \
      cmake --build "/opt/$ver/build" --target winpr --parallel 2; \
      lib="/opt/$ver/build/winpr/libwinpr"; \
      nm -D --defined-only "$lib/libwinpr3.so" | grep -E ' LinkedList_(New|Free|Enumerator_Reset|Enumerator_MoveNext|Enumerator_Current|RemoveFirst|Remove|AddLast|AddFirst)$' >"/opt/$ver/exports.txt"; \
      clang -g -O1 -fsanitize=address -fno-omit-frame-pointer \
        -I"/src/$ver/winpr/include" -I"/opt/$ver/build/winpr/include" \
        /case/linked_list.c -L"$lib" -Wl,-rpath,"$lib" -lwinpr3 \
        -o "/opt/$ver/linked_list"; \
    done
ENV ASAN_OPTIONS=detect_leaks=0:abort_on_error=1:allocator_may_return_null=1
ENTRYPOINT ["/usr/bin/timeout", "15"]
