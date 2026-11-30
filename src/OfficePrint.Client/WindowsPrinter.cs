using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Text;

namespace OfficePrint.Client;

internal static class WindowsPrinter
{
    [DllImport("winspool.drv", EntryPoint = "AddPrinterConnectionW", CharSet = CharSet.Unicode, SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool AddPrinterConnection(string name);

    [DllImport("winspool.drv", EntryPoint = "SetDefaultPrinterW", CharSet = CharSet.Unicode, SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool SetDefaultPrinter(string name);

    [DllImport("winspool.drv", EntryPoint = "GetDefaultPrinterW", CharSet = CharSet.Unicode, SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool GetDefaultPrinter(StringBuilder? buffer, ref uint size);

    public static string GetDefault()
    {
        uint size = 0;
        if (!GetDefaultPrinter(null, ref size))
        {
            var error = Marshal.GetLastWin32Error();
            if (error == 2) return "не выбран";
            if (error != 122) throw new Win32Exception(error);
        }
        if (size == 0) return "не выбран";
        var buffer = new StringBuilder(checked((int)size));
        if (!GetDefaultPrinter(buffer, ref size))
            throw new Win32Exception(Marshal.GetLastWin32Error());
        return buffer.ToString();
    }

    public static void ConnectAndSetDefault(string queue)
    {
        if (!AddPrinterConnection(queue))
        {
            var error = Marshal.GetLastWin32Error();
            if (error is not (1802 or 183)) throw new Win32Exception(error);
        }
        if (!SetDefaultPrinter(queue))
            throw new Win32Exception(Marshal.GetLastWin32Error());
    }
}
