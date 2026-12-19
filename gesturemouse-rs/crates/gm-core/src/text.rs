use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum TextTransformKind {
    Upper,
    Lower,
    Title,
    Sentence,
    NoAccent,
    Clean,
    Slug,
}

pub fn transform_text(input: &str, kind: TextTransformKind) -> String {
    match kind {
        TextTransformKind::Upper => input.to_uppercase(),
        TextTransformKind::Lower => input.to_lowercase(),
        TextTransformKind::Title => to_title_case(input),
        TextTransformKind::Sentence => to_sentence_case(input),
        TextTransformKind::NoAccent => remove_vietnamese_accents(input),
        TextTransformKind::Clean => clean_whitespace(input),
        TextTransformKind::Slug => to_slug(input),
    }
}

fn to_title_case(input: &str) -> String {
    let mut out = String::with_capacity(input.len());
    let mut start_word = true;
    for ch in input.chars() {
        if ch.is_alphanumeric() {
            if start_word {
                for up in ch.to_uppercase() {
                    out.push(up);
                }
                start_word = false;
            } else {
                for lo in ch.to_lowercase() {
                    out.push(lo);
                }
            }
        } else {
            out.push(ch);
            start_word = true;
        }
    }
    out
}

fn to_sentence_case(input: &str) -> String {
    let mut out = String::with_capacity(input.len());
    let mut cap_next = true;
    for ch in input.chars() {
        if cap_next && ch.is_alphabetic() {
            for up in ch.to_uppercase() {
                out.push(up);
            }
            cap_next = false;
        } else {
            for lo in ch.to_lowercase() {
                out.push(lo);
            }
            if matches!(ch, '.' | '!' | '?' | '\n') {
                cap_next = true;
            }
        }
    }
    out
}

fn clean_whitespace(input: &str) -> String {
    input
        .lines()
        .map(|line| line.split_whitespace().collect::<Vec<_>>().join(" "))
        .filter(|line| !line.is_empty())
        .collect::<Vec<_>>()
        .join("\n")
}

/// Bỏ toàn bộ dấu thanh và dấu mũ tiếng Việt (`ăâđêôơư` và chữ hoa tương ứng).
pub fn remove_vietnamese_accents(input: &str) -> String {
    let mut out = String::with_capacity(input.len());
    for ch in input.chars() {
        let mapped = match ch {
            'à' | 'á' | 'ạ' | 'ả' | 'ã' | 'â' | 'ầ' | 'ấ' | 'ậ' | 'ẩ' | 'ẫ' | 'ă' | 'ằ' | 'ắ'
            | 'ặ' | 'ẳ' | 'ẵ' => 'a',
            'À' | 'Á' | 'Ạ' | 'Ả' | 'Ã' | 'Â' | 'Ầ' | 'Ấ' | 'Ậ' | 'Ẩ' | 'Ẫ' | 'Ă' | 'Ằ' | 'Ắ'
            | 'Ặ' | 'Ẳ' | 'Ẵ' => 'A',
            'è' | 'é' | 'ẹ' | 'ẻ' | 'ẽ' | 'ê' | 'ề' | 'ế' | 'ệ' | 'ể' | 'ễ' => 'e',
            'È' | 'É' | 'Ẹ' | 'Ẻ' | 'Ẽ' | 'Ê' | 'Ề' | 'Ế' | 'Ệ' | 'Ể' | 'Ễ' => 'E',
            'ì' | 'í' | 'ị' | 'ỉ' | 'ĩ' => 'i',
            'Ì' | 'Í' | 'Ị' | 'Ỉ' | 'Ĩ' => 'I',
            'ò' | 'ó' | 'ọ' | 'ỏ' | 'õ' | 'ô' | 'ồ' | 'ố' | 'ộ' | 'ổ' | 'ỗ' | 'ơ' | 'ờ' | 'ớ'
            | 'ợ' | 'ở' | 'ỡ' => 'o',
            'Ò' | 'Ó' | 'Ọ' | 'Ỏ' | 'Õ' | 'Ô' | 'Ồ' | 'Ố' | 'Ộ' | 'Ổ' | 'Ỗ' | 'Ơ' | 'Ờ' | 'Ớ'
            | 'Ợ' | 'Ở' | 'Ỡ' => 'O',
            'ù' | 'ú' | 'ụ' | 'ủ' | 'ũ' | 'ư' | 'ừ' | 'ứ' | 'ự' | 'ử' | 'ữ' => 'u',
            'Ù' | 'Ú' | 'Ụ' | 'Ủ' | 'Ũ' | 'Ư' | 'Ừ' | 'Ứ' | 'Ự' | 'Ử' | 'Ữ' => 'U',
            'ỳ' | 'ý' | 'ỵ' | 'ỷ' | 'ỹ' => 'y',
            'Ỳ' | 'Ý' | 'Ỵ' | 'Ỷ' | 'Ỹ' => 'Y',
            'đ' => 'd',
            'Đ' => 'D',
            other => other,
        };
        out.push(mapped);
    }
    out
}

fn to_slug(input: &str) -> String {
    let ascii = remove_vietnamese_accents(input).to_lowercase();
    let mut out = String::with_capacity(ascii.len());
    let mut prev_dash = false;
    for ch in ascii.chars() {
        if ch.is_ascii_alphanumeric() {
            out.push(ch);
            prev_dash = false;
        } else if !prev_dash && !out.is_empty() {
            out.push('-');
            prev_dash = true;
        }
    }
    out.trim_end_matches('-').to_string()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn transforms_vietnamese_text_accurately() {
        assert_eq!(
            transform_text("Cử chỉ chuột Đẹp!", TextTransformKind::NoAccent),
            "Cu chi chuot Dep!"
        );
        assert_eq!(
            transform_text("xin chào   thế giới\n\n  rust  ", TextTransformKind::Clean),
            "xin chào thế giới\nrust"
        );
        assert_eq!(
            transform_text("Cử Chỉ Chuột Nhanh!", TextTransformKind::Slug),
            "cu-chi-chuot-nhanh"
        );
        assert_eq!(
            transform_text("hELLO wORLD", TextTransformKind::Title),
            "Hello World"
        );
        assert_eq!(
            transform_text("hELLO. wORLD!", TextTransformKind::Sentence),
            "Hello. World!"
        );
    }
}
