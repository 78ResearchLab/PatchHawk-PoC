FROM ubuntu:24.04

RUN apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
    --no-install-recommends ca-certificates cmake git g++ ninja-build python3 zlib1g-dev \
    && rm -rf /var/lib/apt/lists/*

# Shallow, sparse fetches exclude upstream's ~200 MB test/model corpus.
# Refuse a moved tag: these are the exact Git commits behind v6.0.5/v6.0.6.
ARG PRE_REV=392a658f9c271be965271f45e7521a1b80ea4392
ARG POST_REV=a79ff6bbce54d3e01186a918dc6374ed55317426
RUN set -eu; \
    for spec in "pre v6.0.5 $PRE_REV" "post v6.0.6 $POST_REV"; do \
      set -- $spec; version="$1"; tag="$2"; revision="$3"; \
      git -c http.version=HTTP/1.1 clone --depth 1 --filter=blob:none \
        --sparse --branch "$tag" https://github.com/assimp/assimp.git "/src/$version"; \
      git -C "/src/$version" sparse-checkout set \
        code include contrib port cmake-modules packaging; \
      test "$(git -C "/src/$version" rev-parse HEAD)" = "$revision"; \
      test -z "$(git -C "/src/$version" status --porcelain)"; \
    done

COPY import.cpp /case/import.cpp
RUN set -eu; \
    for version in pre post; do \
      cmake -S "/src/$version" -B "/build/$version" -G Ninja \
        -DCMAKE_BUILD_TYPE=Debug \
        -DCMAKE_C_FLAGS='-O0 -g1 -fsanitize=address,undefined -fno-omit-frame-pointer' \
        -DCMAKE_CXX_FLAGS='-O0 -g1 -fsanitize=address,undefined -fno-omit-frame-pointer' \
        -DCMAKE_SHARED_LINKER_FLAGS='-fsanitize=address,undefined' \
        -DASSIMP_BUILD_TESTS=OFF -DASSIMP_BUILD_ASSIMP_TOOLS=OFF \
        -DASSIMP_BUILD_ALL_IMPORTERS_BY_DEFAULT=OFF \
        -DASSIMP_BUILD_GLTF_IMPORTER=ON \
        -DASSIMP_BUILD_ALL_EXPORTERS_BY_DEFAULT=OFF \
        -DASSIMP_BUILD_ZLIB=OFF -DASSIMP_BUILD_DRACO=OFF \
        -DASSIMP_WARNINGS_AS_ERRORS=OFF; \
      cmake --build "/build/$version" --parallel 2; \
      g++ -O0 -g1 -fsanitize=address,undefined -fno-omit-frame-pointer \
        -I"/src/$version/include" -I"/build/$version/include" \
        /case/import.cpp -L"/build/$version/bin" -lassimpd \
        -Wl,-rpath,"/build/$version/bin" -o "/case/import-$version"; \
    done

ENV ASAN_OPTIONS=detect_leaks=0:abort_on_error=1:print_stacktrace=1 \
    UBSAN_OPTIONS=print_stacktrace=1:halt_on_error=1
WORKDIR /case
