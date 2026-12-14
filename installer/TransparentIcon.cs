using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Collections.Generic;
using System.Runtime.InteropServices;

public static class CWInstallerIcon {
    // Classic 32-bit DIB with an AND mask for small shell icons, plus PNG for 256px.
    private static byte[] EncodeDib(Bitmap bitmap) {
        int w=bitmap.Width,h=bitmap.Height,maskStride=((w+31)/32)*4;
        using(var memory=new MemoryStream())
        using(var writer=new BinaryWriter(memory)) {
            writer.Write(40); writer.Write(w); writer.Write(h*2);
            writer.Write((ushort)1); writer.Write((ushort)32);
            writer.Write(0); writer.Write(w*h*4); writer.Write(0); writer.Write(0); writer.Write(0); writer.Write(0);
            for(int y=h-1;y>=0;y--) for(int x=0;x<w;x++) {
                Color p=bitmap.GetPixel(x,y);
                writer.Write(p.B); writer.Write(p.G); writer.Write(p.R); writer.Write(p.A);
            }
            for(int y=h-1;y>=0;y--) {
                byte[] mask=new byte[maskStride];
                for(int x=0;x<w;x++) if(bitmap.GetPixel(x,y).A==0) mask[x/8]|=(byte)(0x80>>(x%8));
                writer.Write(mask);
            }
            writer.Flush(); return memory.ToArray();
        }
    }
    [DllImport("shell32.dll",CharSet=CharSet.Unicode)]
    private static extern uint ExtractIconEx(string file,int index,IntPtr[] large,IntPtr[] small,uint count);
    [DllImport("user32.dll")]
    private static extern bool DestroyIcon(IntPtr icon);
    public static void ValidateExecutable(string file) {
        var large=new IntPtr[1]; var small=new IntPtr[1];
        try {
            if(ExtractIconEx(file,0,large,small,1)==0 || large[0]==IntPtr.Zero || small[0]==IntPtr.Zero)
                throw new InvalidDataException("Missing executable icon: "+file);
            foreach(IntPtr handle in new[]{large[0],small[0]}) {
                using(var icon=(Icon)Icon.FromHandle(handle).Clone())
                using(var bitmap=new Bitmap(icon.Width,icon.Height,PixelFormat.Format32bppArgb)) {
                    using(var g=Graphics.FromImage(bitmap)) { g.Clear(Color.White); g.DrawIcon(icon,0,0); }
                    int w=bitmap.Width,h=bitmap.Height;
                    foreach(Color corner in new[]{bitmap.GetPixel(0,0),bitmap.GetPixel(w-1,0),bitmap.GetPixel(0,h-1),bitmap.GetPixel(w-1,h-1)}) {
                        if(corner.R<245 || corner.G<245 || corner.B<245)
                            throw new InvalidDataException("Opaque executable icon corner: "+file+" "+w+"px");
                    }
                    int gold=0;
                    for(int y=0;y<h;y++) for(int x=0;x<w;x++) {
                        Color p=bitmap.GetPixel(x,y);
                        if(p.R>p.B+25 && p.G>p.B+10) gold++;
                    }
                    if(gold==0) throw new InvalidDataException("Gold artwork missing: "+file);
                    Console.WriteLine("Validated extracted "+w+"px icon on white: "+file);
                }
            }
        } finally {
            if(large[0]!=IntPtr.Zero) DestroyIcon(large[0]);
            if(small[0]!=IntPtr.Zero && small[0]!=large[0]) DestroyIcon(small[0]);
        }
    }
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
                        int min = Math.Min(p.R, Math.Min(p.G,p.B));
                        // Remove the dark, near-neutral backing; retain the gold highlights and soft edges.
                        double matte = Math.Max(0.0, Math.Min(1.0,(peak-24.0)/64.0));
                        if (peak < 100 && peak-min < 15) matte=0.0;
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
                    if(width<256) frames.Add(EncodeDib(dest));
                    else using (var encoded = new MemoryStream()) { dest.Save(encoded,ImageFormat.Png); frames.Add(encoded.ToArray()); }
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
