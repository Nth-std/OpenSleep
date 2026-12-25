using System;
using System.ComponentModel;
using System.IO;
using System.Runtime.InteropServices;

internal sealed class PowerMode
{
	private const uint Continuous = 2147483648u;

	private const uint SystemRequired = 1u;

	private static readonly Guid Buttons = new Guid("4f971e89-eebd-4455-a8de-9e59040e7347");

	private static readonly Guid Lid = new Guid("5ca83367-6e45-459f-a27b-476b1d01c936");

	private readonly string recoveryPath = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "OpenSleep", "lid-settings-v1.txt");

	private Guid plan;

	private uint ac;

	private uint dc;

	public bool Active { get; private set; }

	[DllImport("kernel32.dll")]
	private static extern uint SetThreadExecutionState(uint flags);

	[DllImport("kernel32.dll")]
	private static extern IntPtr LocalFree(IntPtr pointer);

	[DllImport("powrprof.dll")]
	private static extern uint PowerGetActiveScheme(IntPtr root, out IntPtr scheme);

	[DllImport("powrprof.dll")]
	private static extern uint PowerSetActiveScheme(IntPtr root, ref Guid scheme);

	[DllImport("powrprof.dll")]
	private static extern uint PowerReadACValueIndex(IntPtr root, ref Guid plan, ref Guid group, ref Guid setting, out uint value);

	[DllImport("powrprof.dll")]
	private static extern uint PowerReadDCValueIndex(IntPtr root, ref Guid plan, ref Guid group, ref Guid setting, out uint value);

	[DllImport("powrprof.dll")]
	private static extern uint PowerWriteACValueIndex(IntPtr root, ref Guid plan, ref Guid group, ref Guid setting, uint value);

	[DllImport("powrprof.dll")]
	private static extern uint PowerWriteDCValueIndex(IntPtr root, ref Guid plan, ref Guid group, ref Guid setting, uint value);

	private static void Check(uint code)
	{
		if (code != 0)
		{
			throw new Win32Exception((int)code);
		}
	}

	private static Guid CurrentPlan()
	{
		Check(PowerGetActiveScheme(IntPtr.Zero, out var scheme));
		try
		{
			return (Guid)Marshal.PtrToStructure(scheme, typeof(Guid));
		}
		finally
		{
			LocalFree(scheme);
		}
	}

	private uint Read(bool plugged)
	{
		Guid group = Buttons;
		Guid setting = Lid;
		Check(plugged ? PowerReadACValueIndex(IntPtr.Zero, ref plan, ref group, ref setting, out var value) : PowerReadDCValueIndex(IntPtr.Zero, ref plan, ref group, ref setting, out value));
		return value;
	}

	private void Write(bool plugged, uint value)
	{
		Guid group = Buttons;
		Guid setting = Lid;
		Check(plugged ? PowerWriteACValueIndex(IntPtr.Zero, ref plan, ref group, ref setting, value) : PowerWriteDCValueIndex(IntPtr.Zero, ref plan, ref group, ref setting, value));
	}

	private void Apply()
	{
		if (CurrentPlan() == plan)
		{
			Check(PowerSetActiveScheme(IntPtr.Zero, ref plan));
		}
	}

	public void Recover()
	{
		if (File.Exists(recoveryPath))
		{
			string[] array = File.ReadAllLines(recoveryPath);
			if (array.Length != 3 || !Guid.TryParse(array[0], out plan) || !uint.TryParse(array[1], out ac) || !uint.TryParse(array[2], out dc) || ac > 3 || dc > 3)
			{
				throw new InvalidDataException(recoveryPath);
			}
			if (ac != 0 && Read(plugged: true) == 0)
			{
				Write(plugged: true, ac);
			}
			if (dc != 0 && Read(plugged: false) == 0)
			{
				Write(plugged: false, dc);
			}
			Apply();
			File.Delete(recoveryPath);
		}
	}

	public void Enable()
	{
		if (Active)
		{
			return;
		}
		Recover();
		plan = CurrentPlan();
		ac = Read(plugged: true);
		dc = Read(plugged: false);
		if (ac > 3 || dc > 3)
		{
			throw new InvalidOperationException("Unknown lid action");
		}
		Directory.CreateDirectory(Path.GetDirectoryName(recoveryPath));
		string text = recoveryPath + ".tmp";
		File.WriteAllLines(text, new string[3]
		{
			plan.ToString(),
			ac.ToString(),
			dc.ToString()
		});
		File.Move(text, recoveryPath);
		try
		{
			if (ac != 0)
			{
				Write(plugged: true, 0u);
			}
			if (dc != 0)
			{
				Write(plugged: false, 0u);
			}
			Apply();
			if (CurrentPlan() != plan || SetThreadExecutionState(2147483649u) == 0)
			{
				throw new InvalidOperationException("Power request failed");
			}
			Active = true;
		}
		catch
		{
			Recover();
			throw;
		}
	}

	public bool PlanChanged()
	{
		if (Active)
		{
			return CurrentPlan() != plan;
		}
		return false;
	}

	public void Disable()
	{
		Recover();
		if (Active && SetThreadExecutionState(2147483648u) == 0)
		{
			throw new InvalidOperationException("Power request failed");
		}
		Active = false;
	}
}
