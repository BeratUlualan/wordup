using System;
using System.Diagnostics;
using System.Runtime.InteropServices;

namespace WordUp
{
    /// <summary>Holds a program and everything it starts, so that all of it can be stopped at once.
    /// Windows also stops them if WordUp itself ends first.</summary>
    sealed class Job : IDisposable
    {
        [StructLayout(LayoutKind.Sequential)]
        struct BasicLimits
        {
            public long PerProcessTime, PerJobTime;
            public uint Flags;
            public UIntPtr MinimumWorkingSet, MaximumWorkingSet;
            public uint ActiveProcesses;
            public UIntPtr Affinity;
            public uint Priority, Scheduling;
        }
        [StructLayout(LayoutKind.Sequential)]
        struct ExtendedLimits
        {
            public BasicLimits Basic;
            public ulong ReadCount, WriteCount, OtherCount, ReadBytes, WriteBytes, OtherBytes;
            public UIntPtr ProcessMemory, JobMemory, PeakProcessMemory, PeakJobMemory;
        }

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern IntPtr CreateJobObject(IntPtr security, string name);
        [DllImport("kernel32.dll")] static extern bool SetInformationJobObject(IntPtr job, int kind, ref ExtendedLimits limits, int size);
        [DllImport("kernel32.dll")] static extern bool AssignProcessToJobObject(IntPtr job, IntPtr process);
        [DllImport("kernel32.dll")] static extern bool TerminateJobObject(IntPtr job, uint code);
        [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr handle);

        const uint KillOnClose = 0x2000;
        const int ExtendedInformation = 9;
        IntPtr handle;

        public Job(Process process)
        {
            handle = CreateJobObject(IntPtr.Zero, null);
            if (handle == IntPtr.Zero) return;
            Limit(KillOnClose);
            if (!AssignProcessToJobObject(handle, process.Handle)) { CloseHandle(handle); handle = IntPtr.Zero; }
        }

        void Limit(uint flags)
        {
            var limits = new ExtendedLimits();
            limits.Basic.Flags = flags;
            SetInformationJobObject(handle, ExtendedInformation, ref limits, Marshal.SizeOf(typeof(ExtendedLimits)));
        }

        /// <summary>False if there is no job, so that the caller can stop the program in another way.</summary>
        public bool Stop() { return handle != IntPtr.Zero && TerminateJobObject(handle, 1); }

        /// <summary>The program ended by itself. What it left running on purpose, such as Ollama's server, may stay.</summary>
        public void Release() { if (handle != IntPtr.Zero) Limit(0); }

        public void Dispose()
        {
            if (handle != IntPtr.Zero) CloseHandle(handle);
            handle = IntPtr.Zero;
        }
    }
}
