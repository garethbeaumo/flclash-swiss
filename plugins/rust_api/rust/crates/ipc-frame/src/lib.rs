//! The four-byte, little-endian length prefix `readFrame` in `core/server.go` reads.
//!
//! Every client of the Core must agree on this layout and on the cap; one copy
//! per client is how the two silently drift apart.

use std::io::{self, Read, Write};

pub const MAX_FRAME_SIZE: usize = 64 * 1024 * 1024;

pub const HEADER_SIZE: usize = 4;

fn too_large() -> io::Error {
    io::Error::new(
        io::ErrorKind::InvalidData,
        format!("IPC frame exceeds {MAX_FRAME_SIZE} bytes"),
    )
}

pub fn encode(payload: &[u8]) -> io::Result<Vec<u8>> {
    if payload.len() > MAX_FRAME_SIZE {
        return Err(too_large());
    }
    let mut frame = Vec::with_capacity(HEADER_SIZE + payload.len());
    frame.extend_from_slice(&(payload.len() as u32).to_le_bytes());
    frame.extend_from_slice(payload);
    Ok(frame)
}

pub fn write(writer: &mut impl Write, payload: &[u8]) -> io::Result<()> {
    writer.write_all(&encode(payload)?)
}

pub fn read(reader: &mut impl Read) -> io::Result<Vec<u8>> {
    let mut header = [0; HEADER_SIZE];
    reader.read_exact(&mut header)?;
    let length = check(u32::from_le_bytes(header))?;
    let mut payload = vec![0; length];
    reader.read_exact(&mut payload)?;
    Ok(payload)
}

fn check(length: u32) -> io::Result<usize> {
    let length = length as usize;
    if length > MAX_FRAME_SIZE {
        return Err(too_large());
    }
    Ok(length)
}

#[cfg(feature = "tokio")]
pub async fn read_async(reader: &mut (impl tokio::io::AsyncRead + Unpin)) -> io::Result<Vec<u8>> {
    use tokio::io::AsyncReadExt;

    let mut header = [0; HEADER_SIZE];
    reader.read_exact(&mut header).await?;
    let length = check(u32::from_le_bytes(header))?;
    let mut payload = vec![0; length];
    reader.read_exact(&mut payload).await?;
    Ok(payload)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_frame_survives_an_encode_and_read_round_trip() {
        let frame = encode(b"hello").expect("encodes");

        assert_eq!(&frame[..HEADER_SIZE], [5, 0, 0, 0]);
        assert_eq!(read(&mut &frame[..]).expect("reads"), b"hello");
    }

    #[test]
    fn an_empty_frame_is_a_frame() {
        let frame = encode(b"").expect("encodes");
        assert!(read(&mut &frame[..]).expect("reads").is_empty());
    }

    #[test]
    fn a_truncated_frame_reads_as_end_of_stream() {
        let frame = encode(b"hello").expect("encodes");

        for len in [0, 2, HEADER_SIZE, frame.len() - 1] {
            assert_eq!(
                read(&mut &frame[..len]).expect_err("must fail").kind(),
                io::ErrorKind::UnexpectedEof,
            );
        }
    }

    #[test]
    fn an_oversized_header_is_rejected_before_its_payload_is_read() {
        let header = (MAX_FRAME_SIZE as u32 + 1).to_le_bytes();

        assert_eq!(
            read(&mut &header[..]).expect_err("must fail").kind(),
            io::ErrorKind::InvalidData,
        );
    }

    #[test]
    fn an_oversized_payload_is_not_encoded() {
        let payload = vec![0; MAX_FRAME_SIZE + 1];

        assert_eq!(
            encode(&payload).expect_err("must fail").kind(),
            io::ErrorKind::InvalidData,
        );
    }

    #[test]
    fn reads_two_frames_from_one_stream() {
        let mut stream = encode(b"first").expect("encodes");
        stream.extend(encode(b"second").expect("encodes"));
        let mut cursor = &stream[..];
        assert_eq!(read(&mut cursor).expect("reads"), b"first");
        assert_eq!(read(&mut cursor).expect("reads"), b"second");
    }

    #[test]
    fn reports_the_cap_it_enforces() {
        assert_eq!(
            encode(&vec![0; MAX_FRAME_SIZE + 1])
                .expect_err("must fail")
                .to_string(),
            format!("IPC frame exceeds {MAX_FRAME_SIZE} bytes")
        );
    }

    #[cfg(feature = "tokio")]
    mod async_io {
        use super::*;

        fn read_all(bytes: &[u8]) -> io::Result<Vec<u8>> {
            let mut reader = bytes;
            tokio::runtime::Builder::new_current_thread()
                .build()
                .expect("runtime")
                .block_on(read_async(&mut reader))
        }

        #[test]
        fn an_async_reader_sees_the_same_frames() {
            let frame = encode(b"hello").expect("encodes");
            assert_eq!(read_all(&frame).expect("reads"), b"hello");
            assert!(read_all(&encode(b"").expect("encodes"))
                .expect("reads")
                .is_empty());
        }

        #[test]
        fn an_async_reader_rejects_an_oversized_header() {
            let header = (MAX_FRAME_SIZE as u32 + 1).to_le_bytes();
            assert_eq!(
                read_all(&header).expect_err("must fail").kind(),
                io::ErrorKind::InvalidData,
            );
        }
    }
}
