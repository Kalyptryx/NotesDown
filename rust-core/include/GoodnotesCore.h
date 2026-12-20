#ifndef GOODNOTES_CORE_H
#define GOODNOTES_CORE_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

typedef struct {
    const char *identifier;
    const char *display_name;
    float spacing_mm;
    float left_margin_mm;
    uint32_t style;
} PaperTemplateInfo;

typedef struct {
    const char *identifier;
    float width_mm;
    float height_mm;
} PaperSizeInfo;

size_t goodnotes_template_count(void);
bool goodnotes_template_info(size_t index, PaperTemplateInfo *output);
size_t goodnotes_paper_size_count(void);
bool goodnotes_paper_size_info(size_t index, bool landscape, PaperSizeInfo *output);
bool goodnotes_is_valid_notebook_title(const uint8_t *bytes, size_t length);
bool goodnotes_is_valid_color_hex(const uint8_t *bytes, size_t length);
uint32_t goodnotes_next_page_number(uint32_t current);

#endif
