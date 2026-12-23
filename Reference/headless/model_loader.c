/* SPDX-License-Identifier: GPL-2.0-or-later */
/* id's r_model.c, called for one model at a time, and what it expects of the rest of the software renderer. */
#include "../ref_soft/r_local.h"

refimport_t ri;
image_t *r_notexture_mip;
int registration_sequence;
unsigned d_8to24table[256];

extern model_t *loadmodel;
extern int modfilelen;

void Mod_LoadAliasModel(model_t *mod, void *buffer);
void Mod_LoadSpriteModel(model_t *mod, void *buffer);
void D_FlushCaches(void) {}
void R_NewMap(void) {}
void R_InitSkyBox(void) {}

/* A name as C reads it. id's tools left stray bytes after the zero in half of the models. */
static void emit_name(const char *name, int size, void (*emit)(const void *, int))
{
    char field[MAX_SKINNAME];

    memset(field, 0, sizeof(field));
    memcpy(field, name, strnlen(name, size));
    emit(field, size);
}

/* Everything that a loaded model holds, but for the position of each part in the file. */
static void emit_alias(dmdl_t *model, void (*emit)(const void *, int))
{
    byte *base = (byte *)model;
    int skin, frame;

    emit(&model->skinwidth, 8);
    emit(&model->num_skins, 24);
    for (skin = 0; skin < model->num_skins; skin++)
        emit_name((char *)base + model->ofs_skins + skin * MAX_SKINNAME, MAX_SKINNAME, emit);
    emit(base + model->ofs_st, model->num_st * (int)sizeof(dstvert_t));
    emit(base + model->ofs_tris, model->num_tris * (int)sizeof(dtriangle_t));
    for (frame = 0; frame < model->num_frames; frame++) {
        daliasframe_t *one = (daliasframe_t *)(base + model->ofs_frames + frame * model->framesize);

        emit(one->scale, 24);
        emit_name(one->name, sizeof(one->name), emit);
        emit(one->verts, model->num_xyz * 4);
    }
    emit(base + model->ofs_glcmds, model->num_glcmds * 4);
}

void load_model(refimport_t *imports, const char *name, byte *data, int length, void (*emit)(const void *, int))
{
    static model_t model;

    memset(&model, 0, sizeof(model));
    strcpy(model.name, name);
    loadmodel = &model;
    modfilelen = length;
    if (LittleLong(*(int *)data) == IDALIASHEADER) {
        model.extradata = Hunk_Begin(0x200000);
        Mod_LoadAliasModel(&model, data);
        emit_alias(model.extradata, emit);
    } else {
        dsprite_t *sprite;

        model.extradata = Hunk_Begin(0x10000);
        Mod_LoadSpriteModel(&model, data);
        sprite = model.extradata;
        emit(&sprite->numframes, 4);
        emit(sprite->frames, sprite->numframes * (int)sizeof(dsprframe_t));
    }
    Hunk_End();
    Hunk_Free(model.extradata);
}
