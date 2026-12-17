using System;
using System.Collections.Generic;

namespace HooglandSetup
{
    // Build tool: Pack.exe <program> <output> <version> <file>...
    static class Pack
    {
        static int Main(string[] args)
        {
            List<string> files = new List<string>(args);
            files.RemoveRange(0, 3);
            Package.Write(args[0], args[1], args[2], files);
            return 0;
        }
    }
}
