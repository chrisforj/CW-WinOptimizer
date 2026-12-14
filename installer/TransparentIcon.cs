using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Drawing.Drawing2D;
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
    // Make one clean master, then resample it. Do not independently threshold
    // tiny icons: that erodes the letter strokes and circle at 16-32 pixels.
    private static Bitmap CleanMaster(Bitmap source) {
        var result=new Bitmap(source.Width,source.Height,PixelFormat.Format32bppArgb);
        for(int y=0;y<source.Height;y++) for(int x=0;x<source.Width;x++) {
            Color p=source.GetPixel(x,y);
            int chroma=Math.Max(0,p.R-p.B);
            double coverage=Math.Max(0.0,Math.Min(1.0,(chroma-5.0)/35.0));
            double brightness=Math.Max(0.0,Math.Min(1.0,(p.R-12.0)/35.0));
            double matte=Math.Min(coverage,brightness);
            int alpha=(int)Math.Round(p.A*matte);
            if(alpha<3) { result.SetPixel(x,y,Color.FromArgb(0,0,0,0)); continue; }
            // Retain a rich gold tonal range, including darker bronze strokes.
            // Avoid unpremultiplying toward white, which washed out the lettering.
            int red=Math.Min(235,Math.Max(106,(int)p.R));
            int green=Math.Min(185,Math.Max(66,(int)p.G));
            int blue=Math.Min(75,Math.Max(12,(int)p.B));
            result.SetPixel(x,y,Color.FromArgb(alpha,red,green,blue));
        }
        return result;
    }
    private static Bitmap ResizeMaster(Bitmap master,int size) {
        var result=new Bitmap(size,size,PixelFormat.Format32bppArgb);
        using(var g=Graphics.FromImage(result)) {
            g.Clear(Color.Transparent);
            g.CompositingMode=CompositingMode.SourceCopy;
            g.CompositingQuality=CompositingQuality.HighQuality;
            g.InterpolationMode=InterpolationMode.HighQualityBicubic;
            g.PixelOffsetMode=PixelOffsetMode.HighQuality;
            using(var attrs=new ImageAttributes()) {
                attrs.SetWrapMode(WrapMode.TileFlipXY);
                g.DrawImage(master,new Rectangle(0,0,size,size),0,0,master.Width,master.Height,GraphicsUnit.Pixel,attrs);
            }
        }
        return result;
    }
    public static void ConvertIcon(byte[] original,string output) {
        var frames=new List<byte[]>();
        var dimensions=new List<int>();
        byte[] masterBytes=null;
        int masterSize=0;
        using(var input=new BinaryReader(new MemoryStream(original))) {
            if(input.ReadUInt16()!=0||input.ReadUInt16()!=1) throw new InvalidDataException("Not an ICO");
            int count=input.ReadUInt16();
            for(int i=0;i<count;i++) {
                input.BaseStream.Position=6+16*i;
                int w=input.ReadByte(); if(w==0) w=256;
                int h=input.ReadByte(); if(h==0) h=256;
                input.ReadByte(); input.ReadByte(); input.ReadUInt16(); input.ReadUInt16();
                int len=input.ReadInt32(),offset=input.ReadInt32();
                if(w!=h) throw new InvalidDataException("Non-square source icon");
                dimensions.Add(w);
                if(w>masterSize) { input.BaseStream.Position=offset; masterBytes=input.ReadBytes(len); masterSize=w; }
            }
        }
        if(masterBytes==null || masterSize<128) throw new InvalidDataException("High resolution icon missing");
        using(var data=new MemoryStream(masterBytes))
        using(var source=new Bitmap(data))
        using(var master=CleanMaster(source)) {
            foreach(int size in dimensions) {
                using(var dest=ResizeMaster(master,size)) {
                    int transparent=0,visible=0;
                    for(int y=0;y<size;y++) for(int x=0;x<size;x++) {
                        int alpha=dest.GetPixel(x,y).A;
                        if(alpha==0) transparent++;
                        if(alpha>120) visible++;
                    }
                    if(transparent==0||visible<size) throw new InvalidDataException("Invalid icon coverage: "+size);
                    if(dest.GetPixel(0,0).A>12||dest.GetPixel(size-1,0).A>12||dest.GetPixel(0,size-1).A>12||dest.GetPixel(size-1,size-1).A>12)
                        throw new InvalidDataException("Opaque corner: "+size);
                    if(size<256) frames.Add(EncodeDib(dest));
                    else using(var encoded=new MemoryStream()) { dest.Save(encoded,ImageFormat.Png); frames.Add(encoded.ToArray()); }
                    // Publish native-size visual proof on light and dark surfaces.
                    string previewDir=Path.Combine(Path.GetDirectoryName(output),"icon-preview");
                    Directory.CreateDirectory(previewDir);
                    using(var preview=new Bitmap(size*2,size,PixelFormat.Format32bppArgb))
                    using(var g=Graphics.FromImage(preview)) {
                        g.Clear(Color.White);
                        using(var dark=new SolidBrush(Color.FromArgb(25,25,25))) g.FillRectangle(dark,size,0,size,size);
                        g.DrawImageUnscaled(dest,0,0);
                        g.DrawImageUnscaled(dest,size,0);
                        preview.Save(Path.Combine(previewDir,"CW-"+size+".png"),ImageFormat.Png);
                    }
                }
            }
        }
        using(var writer=new BinaryWriter(File.Create(output))) {
            writer.Write((ushort)0); writer.Write((ushort)1); writer.Write((ushort)frames.Count);
            int offset=6+16*frames.Count;
            for(int i=0;i<frames.Count;i++) {
                byte size=(byte)(dimensions[i]==256?0:dimensions[i]);
                writer.Write(size); writer.Write(size); writer.Write((byte)0); writer.Write((byte)0);
                writer.Write((ushort)1); writer.Write((ushort)32);
                writer.Write(frames[i].Length); writer.Write(offset); offset+=frames[i].Length;
            }
            foreach(var frame in frames) writer.Write(frame);
        }
    }
}
