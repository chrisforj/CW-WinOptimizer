using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Collections.Generic;

public static class CWInstallerIcon {
    public static void ConvertIcon(byte[] original, string output) {
        var frames = new List<byte[]>();
        var dimensions = new List<int>();
        using (var input = new BinaryReader(new MemoryStream(original))) {
            if (input.ReadUInt16() != 0 || input.ReadUInt16() != 1) throw new InvalidDataException("Not an ICO");
            int count = input.ReadUInt16();
            for (int i = 0; i < count; i++) {
                input.BaseStream.Position = 6 + 16*i;
                int width = input.ReadByte(); if (width == 0) width = 256;
                int height = input.ReadByte(); if (height == 0) height = 256;
                input.ReadByte(); input.ReadByte(); input.ReadUInt16(); input.ReadUInt16();
                int length = input.ReadInt32(), offset = input.ReadInt32();
                input.BaseStream.Position = offset;
                byte[] bytes = input.ReadBytes(length);
                // Source contains PNG-encoded RGBA frames. Preserve all native icon sizes.
                using (var data = new MemoryStream(bytes))
                using (var source = new Bitmap(data))
                using (var dest = new Bitmap(width,height,PixelFormat.Format32bppArgb)) {
                    int transparent = 0, visible = 0;
                    for (int y=0; y<height; y++) for (int x=0; x<width; x++) {
                        Color p = source.GetPixel(x,y);
                        int peak = Math.Max(p.R, Math.Max(p.G,p.B));
                        // Soft black matte: keep metallic gold and remove neutral dark backing.
                        double matte = Math.Max(0.0, Math.Min(1.0,(peak-24.0)/64.0));
                        int alpha = (int)Math.Round(p.A * matte);
                        if (alpha <= 2) { dest.SetPixel(x,y,Color.FromArgb(0,0,0,0)); transparent++; }
                        else {
                            // Decontaminate partially transparent pixels from their black matte.
                            double factor = Math.Max(matte,0.1);
                            int red = Math.Min(255,(int)Math.Round(p.R/factor));
                            int green = Math.Min(255,(int)Math.Round(p.G/factor));
                            int blue = Math.Min(255,(int)Math.Round(p.B/factor));
                            dest.SetPixel(x,y,Color.FromArgb(alpha,red,green,blue));
                            if(alpha>160) visible++;
                        }
                    }
                    if (transparent == 0 || visible == 0) throw new InvalidDataException("Invalid transparency at icon size "+width);
                    if (dest.GetPixel(0,0).A > 12 || dest.GetPixel(width-1,0).A > 12 || dest.GetPixel(0,height-1).A > 12 || dest.GetPixel(width-1,height-1).A > 12)
                        throw new InvalidDataException("Opaque corner at icon size "+width);
                    using (var encoded = new MemoryStream()) { dest.Save(encoded,ImageFormat.Png); frames.Add(encoded.ToArray()); }
                    dimensions.Add(width);
                }
            }
        }
        using (var writer = new BinaryWriter(File.Create(output))) {
            writer.Write((ushort)0); writer.Write((ushort)1); writer.Write((ushort)frames.Count);
            int offset=6+16*frames.Count;
            for (int i=0;i<frames.Count;i++) {
                byte size=(byte)(dimensions[i]==256?0:dimensions[i]);
                writer.Write(size); writer.Write(size); writer.Write((byte)0); writer.Write((byte)0);
                writer.Write((ushort)1); writer.Write((ushort)32);
                writer.Write(frames[i].Length); writer.Write(offset);
                offset+=frames[i].Length;
            }
            foreach (var frame in frames) writer.Write(frame);
        }
    }
}
