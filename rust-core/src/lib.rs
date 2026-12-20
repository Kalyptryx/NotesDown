use std::ffi::c_char;
use std::ptr;
use std::slice;
use std::str;

#[repr(C)]
pub struct PaperTemplateInfo {
    pub identifier: *const c_char,
    pub display_name: *const c_char,
    pub spacing_mm: f32,
    pub left_margin_mm: f32,
    pub style: u32,
}

#[repr(C)]
pub struct PaperSizeInfo {
    pub identifier: *const c_char,
    pub width_mm: f32,
    pub height_mm: f32,
}

const TEMPLATES: [PaperTemplateInfo; 16] = [
    PaperTemplateInfo {
        identifier: b"blank\0".as_ptr().cast(),
        display_name: b"Blank\0".as_ptr().cast(),
        spacing_mm: 0.0,
        left_margin_mm: 0.0,
        style: 0,
    },
    PaperTemplateInfo {
        identifier: b"ruled\0".as_ptr().cast(),
        display_name: b"College-Ruled\0".as_ptr().cast(),
        spacing_mm: 7.1,
        left_margin_mm: 25.0,
        style: 1,
    },
    PaperTemplateInfo {
        identifier: b"wide-ruled\0".as_ptr().cast(),
        display_name: b"Wide-Ruled\0".as_ptr().cast(),
        spacing_mm: 8.7,
        left_margin_mm: 25.0,
        style: 1,
    },
    PaperTemplateInfo {
        identifier: b"narrow-ruled\0".as_ptr().cast(),
        display_name: b"Narrow-Ruled\0".as_ptr().cast(),
        spacing_mm: 6.4,
        left_margin_mm: 25.0,
        style: 1,
    },
    PaperTemplateInfo {
        identifier: b"fine-ruled\0".as_ptr().cast(),
        display_name: b"Fine-Ruled\0".as_ptr().cast(),
        spacing_mm: 5.0,
        left_margin_mm: 25.0,
        style: 1,
    },
    PaperTemplateInfo {
        identifier: b"graph\0".as_ptr().cast(),
        display_name: b"Graph 5 mm\0".as_ptr().cast(),
        spacing_mm: 5.0,
        left_margin_mm: 0.0,
        style: 2,
    },
    PaperTemplateInfo {
        identifier: b"dotted\0".as_ptr().cast(),
        display_name: b"Dotted 5 mm\0".as_ptr().cast(),
        spacing_mm: 5.0,
        left_margin_mm: 0.0,
        style: 3,
    },
    PaperTemplateInfo {
        identifier: b"music\0".as_ptr().cast(),
        display_name: b"Music\0".as_ptr().cast(),
        spacing_mm: 8.0,
        left_margin_mm: 0.0,
        style: 4,
    },
    PaperTemplateInfo {
        identifier: b"cornell\0".as_ptr().cast(),
        display_name: b"Cornell Notes\0".as_ptr().cast(),
        spacing_mm: 7.1,
        left_margin_mm: 48.0,
        style: 5,
    },
    PaperTemplateInfo {
        identifier: b"ruled-right\0".as_ptr().cast(),
        display_name: b"Ruled - Right Margin\0".as_ptr().cast(),
        spacing_mm: 7.1,
        left_margin_mm: 0.0,
        style: 6,
    },
    PaperTemplateInfo {
        identifier: b"fine-graph\0".as_ptr().cast(),
        display_name: b"Fine Graph\0".as_ptr().cast(),
        spacing_mm: 2.5,
        left_margin_mm: 0.0,
        style: 7,
    },
    PaperTemplateInfo {
        identifier: b"isometric\0".as_ptr().cast(),
        display_name: b"Isometric Grid\0".as_ptr().cast(),
        spacing_mm: 5.0,
        left_margin_mm: 0.0,
        style: 8,
    },
    PaperTemplateInfo {
        identifier: b"logarithmic\0".as_ptr().cast(),
        display_name: b"Logarithmic Grid\0".as_ptr().cast(),
        spacing_mm: 5.0,
        left_margin_mm: 0.0,
        style: 9,
    },
    PaperTemplateInfo {
        identifier: b"semi-logarithmic\0".as_ptr().cast(),
        display_name: b"Semi-logarithmic Grid\0".as_ptr().cast(),
        spacing_mm: 5.0,
        left_margin_mm: 0.0,
        style: 10,
    },
    PaperTemplateInfo {
        identifier: b"number-line\0".as_ptr().cast(),
        display_name: b"Number Line\0".as_ptr().cast(),
        spacing_mm: 5.0,
        left_margin_mm: 0.0,
        style: 11,
    },
    PaperTemplateInfo {
        identifier: b"planner\0".as_ptr().cast(),
        display_name: b"Planner\0".as_ptr().cast(),
        spacing_mm: 10.0,
        left_margin_mm: 0.0,
        style: 12,
    },
];

const PAPER_SIZES: [(f32, f32); 9] = [
    (841.0, 1189.0),
    (594.0, 841.0),
    (420.0, 594.0),
    (297.0, 420.0),
    (210.0, 297.0),
    (148.0, 210.0),
    (105.0, 148.0),
    (74.0, 105.0),
    (52.0, 74.0),
];

#[no_mangle]
pub extern "C" fn goodnotes_template_count() -> usize {
    TEMPLATES.len()
}

#[no_mangle]
pub extern "C" fn goodnotes_paper_size_count() -> usize {
    PAPER_SIZES.len()
}

#[no_mangle]
pub extern "C" fn goodnotes_paper_size_info(
    index: usize,
    landscape: bool,
    output: *mut PaperSizeInfo,
) -> bool {
    if output.is_null() || index >= PAPER_SIZES.len() {
        return false;
    }

    let (width, height) = PAPER_SIZES[index];
    let (width, height) = if landscape {
        (height, width)
    } else {
        (width, height)
    };
    let identifier = match index {
        0 => b"A0\0".as_ptr(),
        1 => b"A1\0".as_ptr(),
        2 => b"A2\0".as_ptr(),
        3 => b"A3\0".as_ptr(),
        4 => b"A4\0".as_ptr(),
        5 => b"A5\0".as_ptr(),
        6 => b"A6\0".as_ptr(),
        7 => b"A7\0".as_ptr(),
        _ => b"A8\0".as_ptr(),
    };
    unsafe {
        ptr::write(
            output,
            PaperSizeInfo {
                identifier: identifier.cast(),
                width_mm: width,
                height_mm: height,
            },
        );
    }
    true
}

#[no_mangle]
pub extern "C" fn goodnotes_template_info(index: usize, output: *mut PaperTemplateInfo) -> bool {
    if output.is_null() {
        return false;
    }
    let Some(template) = TEMPLATES.get(index) else {
        return false;
    };
    unsafe {
        ptr::write(
            output,
            PaperTemplateInfo {
                identifier: template.identifier,
                display_name: template.display_name,
                spacing_mm: template.spacing_mm,
                left_margin_mm: template.left_margin_mm,
                style: template.style,
            },
        );
    }
    true
}

#[no_mangle]
pub extern "C" fn goodnotes_is_valid_color_hex(bytes: *const u8, length: usize) -> bool {
    if bytes.is_null() || length != 7 {
        return false;
    }
    let bytes = unsafe { slice::from_raw_parts(bytes, length) };
    bytes[0] == b'#' && bytes[1..].iter().all(u8::is_ascii_hexdigit)
}

#[no_mangle]
pub extern "C" fn goodnotes_is_valid_notebook_title(bytes: *const u8, length: usize) -> bool {
    if bytes.is_null() || length == 0 || length > isize::MAX as usize {
        return false;
    }
    let bytes = unsafe { slice::from_raw_parts(bytes, length) };
    let Ok(title) = str::from_utf8(bytes) else {
        return false;
    };
    !title.trim().is_empty() && title.chars().count() <= 80
}

#[no_mangle]
pub extern "C" fn goodnotes_next_page_number(current: u32) -> u32 {
    current.saturating_add(1)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn exposes_expected_paper_templates() {
        assert_eq!(goodnotes_template_count(), 16);
        let mut template = PaperTemplateInfo {
            identifier: std::ptr::null(),
            display_name: std::ptr::null(),
            spacing_mm: 0.0,
            left_margin_mm: 0.0,
            style: 0,
        };
        assert!(goodnotes_template_info(1, &mut template));
        assert_eq!(template.spacing_mm, 7.1);
        assert_eq!(template.style, 1);
        assert!(!goodnotes_template_info(16, &mut template));
        assert!(!goodnotes_template_info(0, std::ptr::null_mut()));
    }

    #[test]
    fn exposes_iso_a_sizes_in_both_orientations() {
        assert_eq!(goodnotes_paper_size_count(), 9);
        let mut size = PaperSizeInfo {
            identifier: std::ptr::null(),
            width_mm: 0.0,
            height_mm: 0.0,
        };
        assert!(goodnotes_paper_size_info(4, false, &mut size));
        assert_eq!(size.width_mm, 210.0);
        assert_eq!(size.height_mm, 297.0);
        assert!(goodnotes_paper_size_info(4, true, &mut size));
        assert_eq!(size.width_mm, 297.0);
        assert_eq!(size.height_mm, 210.0);
        assert!(!goodnotes_paper_size_info(9, false, &mut size));
    }

    #[test]
    fn validates_notebook_titles_without_lossy_utf8() {
        let title = "  Vorlesung 📝  ";
        assert!(goodnotes_is_valid_notebook_title(
            title.as_ptr(),
            title.len()
        ));
        assert!(!goodnotes_is_valid_notebook_title(b"  ".as_ptr(), 2));
        assert!(!goodnotes_is_valid_notebook_title(b"\xff".as_ptr(), 1));
        assert!(!goodnotes_is_valid_notebook_title(std::ptr::null(), 1));
        assert!(!goodnotes_is_valid_notebook_title(b"".as_ptr(), 0));
        assert!(!goodnotes_is_valid_notebook_title(
            b"x".as_ptr(),
            isize::MAX as usize + 1
        ));
        let too_long = "x".repeat(81);
        assert!(!goodnotes_is_valid_notebook_title(
            too_long.as_ptr(),
            too_long.len()
        ));
    }

    #[test]
    fn validates_hex_colors() {
        assert!(goodnotes_is_valid_color_hex(b"#A0b1C2".as_ptr(), 7));
        assert!(!goodnotes_is_valid_color_hex(b"ffffff".as_ptr(), 6));
        assert!(!goodnotes_is_valid_color_hex(b"#xyz123".as_ptr(), 7));
        assert!(!goodnotes_is_valid_color_hex(std::ptr::null(), 7));
    }

    #[test]
    fn page_number_does_not_overflow() {
        assert_eq!(goodnotes_next_page_number(0), 1);
        assert_eq!(goodnotes_next_page_number(u32::MAX), u32::MAX);
    }
}
