use std::io;
use tokio::io::AsyncRead;

pub use ipc_frame::encode;

pub async fn read(reader: &mut (impl AsyncRead + Unpin)) -> io::Result<Vec<u8>> {
    ipc_frame::read_async(reader).await
}
