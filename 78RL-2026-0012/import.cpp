// Library entry through Assimp's exported C API, never an importer internals call.
#include <assimp/cimport.h>
#include <assimp/scene.h>

#include <cstdio>

int main(int argc, char **argv) {
    if (argc != 2) {
        std::fprintf(stderr, "usage: import <model.gltf>\n");
        return 64;
    }
    const aiScene *scene = aiImportFile(argv[1], 0);
    if (!scene) {
        std::fprintf(stderr, "import failed: %s\n", aiGetErrorString());
        return 2;
    }
    if (scene->mNumMeshes == 0 || !scene->mMeshes[0]) {
        std::fprintf(stderr, "imported scene without a first mesh\n");
        aiReleaseImport(scene);
        return 3;
    }
    std::printf("imported: meshes=%u first_mesh_faces=%u\n",
                scene->mNumMeshes, scene->mMeshes[0]->mNumFaces);
    aiReleaseImport(scene);
    return 0;
}
