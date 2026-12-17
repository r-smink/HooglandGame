using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;
using System.Security.Cryptography;

namespace HooglandSetup
{
    class DamagedPackageException : Exception { }

    class PackedFile
    {
        public string Name;
        public long Size;
        public byte[] Hash;
        public List<int> Chunks = new List<int>();
    }

    // The compressed game, stored behind the program code of the setup exe:
    // magic, total length, manifest length, manifest hash, manifest, chunks.
    // The start is found through the PE header, so a later code signature at the end does no harm.
    class Package
    {
        const int ChunkSize = 16 * 1024 * 1024;
        const int HeaderSize = 8 + 8 + 4 + 32;
        static readonly byte[] Magic = { 72, 67, 80, 75, 71, 48, 48, 49 };

        public string Version;
        public List<PackedFile> Files = new List<PackedFile>();
        public long StubLength;
        public string SetupExe;
        long dataStart;

        public long TotalSize
        {
            get { long sum = 0; foreach (PackedFile f in Files) sum += f.Size; return sum; }
        }

        // Returns null when the exe holds no package.
        public static Package Open(string exe)
        {
            using (FileStream stream = File.OpenRead(exe))
            {
                Package package = new Package();
                package.SetupExe = exe;
                package.StubLength = ProgramLength(stream);
                if (stream.Length <= package.StubLength) return null;
                if (stream.Length < package.StubLength + HeaderSize) throw new DamagedPackageException();
                stream.Position = package.StubLength;
                BinaryReader reader = new BinaryReader(stream);
                if (!Same(reader.ReadBytes(8), Magic)) throw new DamagedPackageException();
                long total = reader.ReadInt64();
                int length = reader.ReadInt32();
                byte[] hash = reader.ReadBytes(32);
                if (length <= 0 || length > 1 << 20 || stream.Length < package.StubLength + total) throw new DamagedPackageException();
                byte[] manifest = reader.ReadBytes(length);
                using (SHA256 sha = new SHA256CryptoServiceProvider())
                    if (!Same(sha.ComputeHash(manifest), hash)) throw new DamagedPackageException();
                package.dataStart = package.StubLength + HeaderSize + length;
                package.ReadManifest(manifest);
                return package;
            }
        }

        // Unpacks one file and checks its hash. `progress` gets the bytes done and may throw to stop.
        public void Extract(PackedFile file, string target, Action<long> progress)
        {
            using (FileStream input = File.OpenRead(SetupExe))
            using (FileStream output = new FileStream(target, FileMode.Create, FileAccess.Write, FileShare.None, 1 << 20))
            using (SHA256 sha = new SHA256CryptoServiceProvider())
            using (Codec codec = new Codec(false))
            {
                input.Position = Offset(file);
                output.SetLength(file.Size);
                byte[] packed = new byte[0];
                byte[] plain = new byte[(int)Math.Min(ChunkSize, file.Size)];
                long left = file.Size;
                foreach (int length in file.Chunks)
                {
                    progress(file.Size - left);
                    if (packed.Length < length) packed = new byte[length];
                    ReadFully(input, packed, length);
                    int size = (int)Math.Min(ChunkSize, left);
                    codec.Decompress(packed, length, plain, size);
                    sha.TransformBlock(plain, 0, size, null, 0);
                    output.Write(plain, 0, size);
                    left -= size;
                }
                sha.TransformFinalBlock(new byte[0], 0, 0);
                if (left != 0 || !Same(sha.Hash, file.Hash)) throw new DamagedPackageException();
                output.Flush(true);
                progress(file.Size);
            }
        }

        // Writes the setup exe: the program code followed by the compressed files.
        public static void Write(string stub, string output, string version, IList<string> sources)
        {
            Package package = new Package();
            package.Version = version;
            string data = output + ".data";
            using (FileStream target = File.Create(data))
            using (Codec codec = new Codec(true))
                foreach (string source in sources) package.Files.Add(Pack(source, target, codec));

            byte[] manifest = package.WriteManifest();
            using (FileStream target = File.Create(output))
            {
                byte[] code = File.ReadAllBytes(stub);
                using (MemoryStream check = new MemoryStream(code))
                    if (ProgramLength(check) != code.Length) throw new InvalidDataException("Unexpected data behind the program code");
                target.Write(code, 0, code.Length);
                BinaryWriter writer = new BinaryWriter(target);
                writer.Write(Magic);
                writer.Write((long)HeaderSize + manifest.Length + new FileInfo(data).Length);
                writer.Write(manifest.Length);
                using (SHA256 sha = new SHA256CryptoServiceProvider()) writer.Write(sha.ComputeHash(manifest));
                writer.Write(manifest);
                writer.Flush();
                using (FileStream input = File.OpenRead(data)) input.CopyTo(target);
            }
            File.Delete(data);
        }

        static PackedFile Pack(string source, Stream target, Codec codec)
        {
            PackedFile file = new PackedFile();
            file.Name = Path.GetFileName(source);
            using (FileStream input = File.OpenRead(source))
            using (SHA256 sha = new SHA256CryptoServiceProvider())
            {
                file.Size = input.Length;
                byte[] plain = new byte[ChunkSize];
                for (long left = input.Length; left > 0; )
                {
                    int size = (int)Math.Min(ChunkSize, left);
                    ReadFully(input, plain, size);
                    sha.TransformBlock(plain, 0, size, null, 0);
                    byte[] packed = codec.Compress(plain, size);
                    target.Write(packed, 0, packed.Length);
                    file.Chunks.Add(packed.Length);
                    left -= size;
                }
                sha.TransformFinalBlock(new byte[0], 0, 0);
                file.Hash = sha.Hash;
            }
            return file;
        }

        byte[] WriteManifest()
        {
            MemoryStream memory = new MemoryStream();
            BinaryWriter writer = new BinaryWriter(memory);
            writer.Write(Version);
            writer.Write(Files.Count);
            foreach (PackedFile file in Files)
            {
                writer.Write(file.Name);
                writer.Write(file.Size);
                writer.Write(file.Hash);
                writer.Write(file.Chunks.Count);
                foreach (int chunk in file.Chunks) writer.Write(chunk);
            }
            writer.Flush();
            return memory.ToArray();
        }

        void ReadManifest(byte[] manifest)
        {
            BinaryReader reader = new BinaryReader(new MemoryStream(manifest));
            Version = reader.ReadString();
            int count = reader.ReadInt32();
            for (int i = 0; i < count; i++)
            {
                PackedFile file = new PackedFile();
                file.Name = reader.ReadString();
                file.Size = reader.ReadInt64();
                file.Hash = reader.ReadBytes(32);
                int chunks = reader.ReadInt32();
                for (int c = 0; c < chunks; c++) file.Chunks.Add(reader.ReadInt32());
                Files.Add(file);
            }
        }

        long Offset(PackedFile wanted)
        {
            long offset = dataStart;
            foreach (PackedFile file in Files)
            {
                if (file == wanted) break;
                foreach (int chunk in file.Chunks) offset += chunk;
            }
            return offset;
        }

        // End of the last section of a Windows program.
        static long ProgramLength(Stream stream)
        {
            BinaryReader reader = new BinaryReader(stream);
            stream.Position = 0x3C;
            long pe = reader.ReadInt32();
            stream.Position = pe + 6;
            int sections = reader.ReadUInt16();
            stream.Position = pe + 20;
            long table = pe + 24 + reader.ReadUInt16();
            long end = 0;
            for (int i = 0; i < sections; i++)
            {
                stream.Position = table + i * 40 + 16;
                long size = reader.ReadUInt32();
                end = Math.Max(end, size + reader.ReadUInt32());
            }
            return end;
        }

        static void ReadFully(Stream stream, byte[] buffer, int count)
        {
            for (int done = 0; done < count; )
            {
                int read = stream.Read(buffer, done, count - done);
                if (read == 0) throw new DamagedPackageException();
                done += read;
            }
        }

        static bool Same(byte[] a, byte[] b)
        {
            if (a.Length != b.Length) return false;
            for (int i = 0; i < a.Length; i++) if (a[i] != b[i]) return false;
            return true;
        }
    }

    // LZMS compression that is part of Windows 8 and later.
    sealed class Codec : IDisposable
    {
        const int Lzms = 5;
        readonly bool compress;
        IntPtr handle;

        public Codec(bool compress)
        {
            this.compress = compress;
            bool ok = compress ? CreateCompressor(Lzms, IntPtr.Zero, out handle) : CreateDecompressor(Lzms, IntPtr.Zero, out handle);
            if (!ok) throw new System.ComponentModel.Win32Exception();
            int block = 64 * 1024 * 1024;
            if (compress && !SetCompressorInformation(handle, 1, ref block, (IntPtr)4)) throw new System.ComponentModel.Win32Exception();
        }

        public byte[] Compress(byte[] data, int size)
        {
            byte[] buffer = new byte[size + 65536];
            IntPtr used;
            if (!Compress(handle, data, (IntPtr)size, buffer, (IntPtr)buffer.Length, out used)) throw new System.ComponentModel.Win32Exception();
            Array.Resize(ref buffer, (int)used);
            return buffer;
        }

        public void Decompress(byte[] data, int length, byte[] output, int size)
        {
            IntPtr used;
            if (!Decompress(handle, data, (IntPtr)length, output, (IntPtr)size, out used) || (long)used != size)
                throw new DamagedPackageException();
        }

        public void Dispose()
        {
            if (handle == IntPtr.Zero) return;
            if (compress) CloseCompressor(handle); else CloseDecompressor(handle);
            handle = IntPtr.Zero;
        }

        [DllImport("cabinet.dll", SetLastError = true)]
        static extern bool CreateCompressor(int algorithm, IntPtr allocation, out IntPtr handle);
        [DllImport("cabinet.dll", SetLastError = true)]
        static extern bool SetCompressorInformation(IntPtr handle, int kind, ref int value, IntPtr size);
        [DllImport("cabinet.dll", SetLastError = true)]
        static extern bool Compress(IntPtr handle, byte[] data, IntPtr size, byte[] output, IntPtr capacity, out IntPtr used);
        [DllImport("cabinet.dll")]
        static extern bool CloseCompressor(IntPtr handle);
        [DllImport("cabinet.dll", SetLastError = true)]
        static extern bool CreateDecompressor(int algorithm, IntPtr allocation, out IntPtr handle);
        [DllImport("cabinet.dll", SetLastError = true)]
        static extern bool Decompress(IntPtr handle, byte[] data, IntPtr size, byte[] output, IntPtr capacity, out IntPtr used);
        [DllImport("cabinet.dll")]
        static extern bool CloseDecompressor(IntPtr handle);
    }
}
