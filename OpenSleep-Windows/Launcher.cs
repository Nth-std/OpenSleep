using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Reflection;
using System.Threading;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Markup;
using System.Windows.Media;
using System.Windows.Media.Effects;
using System.Windows.Media.Imaging;
using System.Windows.Shapes;
using System.Windows.Threading;

internal sealed class Launcher
{
	private readonly Window window;

	private readonly PowerMode power;

	private readonly Dictionary<string, string> labels;

	private readonly DispatcherTimer timer;

	private readonly Stopwatch elapsed;

	private TimeSpan duration;

	[STAThread]
	private static int Main()
	{
		//IL_0045: Unknown result type (might be due to invalid IL or missing references)
		using Mutex mutex = new Mutex(initiallyOwned: false, "Local\\OpenSleep.Lid");
		try
		{
			try
			{
				if (!mutex.WaitOne(0))
				{
					return 0;
				}
			}
			catch (AbandonedMutexException)
			{
			}
			try
			{
				new Launcher().Run();
			}
			finally
			{
				mutex.ReleaseMutex();
			}
			return 0;
		}
		catch (Exception ex2)
		{
			MessageBox.Show(ex2.Message, "OpenSleep", (MessageBoxButton)0, (MessageBoxImage)16);
			return 1;
		}
	}

	private static Stream Asset(string name)
	{
		return Assembly.GetExecutingAssembly().GetManifestResourceStream(name);
	}

	private T Control<T>(string name) where T : FrameworkElement
	{
		object obj = ((FrameworkElement)window).FindName(name);
		T val = (T)((obj is T) ? obj : null);
		if (val == null)
		{
			throw new InvalidDataException(name);
		}
		return val;
	}

	private void Bind(string name, Action click, string tooltip = null)
	{
		//IL_001d: Unknown result type (might be due to invalid IL or missing references)
		//IL_0027: Expected Obj, but got Unknown
		Button val = Control<Button>(name);
		((ButtonBase)val).Click += (object param0, RoutedEventArgs param1) =>
		{
			click();
		};
		if (tooltip != null)
		{
			((FrameworkElement)val).ToolTip = tooltip;
			AutomationProperties.SetName((DependencyObject)(object)val, tooltip);
		}
	}

	private Launcher()
	{
		//IL_002f: Unknown result type (might be due to invalid IL or missing references)
		//IL_0039: Expected Obj, but got Unknown
		//IL_00f4: Unknown result type (might be due to invalid IL or missing references)
		//IL_00fe: Expected Obj, but got Unknown
		//IL_0118: Unknown result type (might be due to invalid IL or missing references)
		//IL_011f: Expected Obj, but got Unknown
		//IL_0177: Unknown result type (might be due to invalid IL or missing references)
		//IL_017e: Expected Obj, but got Unknown
		//IL_018b: Unknown result type (might be due to invalid IL or missing references)
		//IL_0302: Unknown result type (might be due to invalid IL or missing references)
		//IL_0309: Expected Obj, but got Unknown
		//IL_03af: Unknown result type (might be due to invalid IL or missing references)
		//IL_03b9: Expected Obj, but got Unknown
		//IL_0321: Unknown result type (might be due to invalid IL or missing references)
		//IL_0328: Expected Obj, but got Unknown
		//IL_03cb: Unknown result type (might be due to invalid IL or missing references)
		//IL_03d2: Expected Obj, but got Unknown
		KeyEventHandler val3 = null;
		power = new PowerMode();
		labels = new Dictionary<string, string>();
		timer = new DispatcherTimer();
		elapsed = new Stopwatch();
		string twoLetterISOLanguageName = CultureInfo.CurrentUICulture.TwoLetterISOLanguageName;
		int num = ((twoLetterISOLanguageName == "ru") ? 1 : ((twoLetterISOLanguageName == "es") ? 2 : 3));
		using (StreamReader streamReader = new StreamReader(Asset("Strings.tsv")))
		{
			string text;
			while ((text = streamReader.ReadLine()) != null)
			{
				string[] array = text.Split(new char[1] { '\t' });
				labels.Add(array[0], array[num].Replace("\\n", "\n"));
			}
		}
		using (Stream stream = Asset("Window.xaml"))
		{
			window = (Window)XamlReader.Load(stream);
		}
		using (Stream stream2 = Asset("OpenSleep.ico"))
		{
			System.Drawing.Icon val5 = new System.Drawing.Icon(stream2, 64, 64);
			try
			{
				window.Icon = (ImageSource)(object)Imaging.CreateBitmapSourceFromHIcon(val5.Handle, Int32Rect.Empty, BitmapSizeOptions.FromEmptyOptions());
			}
			finally
			{
				((IDisposable)val5)?.Dispose();
			}
		}
		Control<TextBlock>("Warning").Text = labels["warn"];
		Control<TextBlock>("TimerTitle").Text = labels["timer"];
		Control<TextBlock>("Unit").Text = labels["min"];
		Bind("Toggle", () =>
		{
			if (power.Active)
			{
				TurnOff();
			}
			else
			{
				TurnOn();
			}
		});
		Bind("Help", () =>
		{
			//IL_001b: Unknown result type (might be due to invalid IL or missing references)
			MessageBox.Show(window, labels["about"], "OpenSleep");
		}, labels["help"]);
		Preset("Short", 15);
		Preset("Medium", 30);
		Preset("Long", 60);
		TextBox minutes = Control<TextBox>("Minutes");
		((FrameworkElement)minutes).ToolTip = labels["custom"];
		AutomationProperties.SetName((DependencyObject)(object)minutes, labels["custom"]);
		((UIElement)minutes).GotKeyboardFocus += (object param0, KeyboardFocusChangedEventArgs param1) =>
		{
			((TextBoxBase)minutes).SelectAll();
		};
		TextBox val8 = minutes;
		if (val3 == null)
		{
			val3 = (object sender, KeyEventArgs e) =>
			{
				//IL_0001: Unknown result type (might be due to invalid IL or missing references)
				//IL_0007: Invalid comparison between Unknown and I4
				if ((int)e.Key == 6)
				{
					((RoutedEventArgs)e).Handled = true;
					Custom();
				}
			};
		}
		((UIElement)val8).KeyDown += val3;
		Bind("Start", Custom, labels["timer"]);
		Bind("Cancel", Cancel, labels["cancel"]);
		timer.Interval = TimeSpan.FromSeconds(1.0);
		timer.Tick += (object param0, EventArgs param1) =>
		{
			Tick();
		};
		window.Closing += (object sender, CancelEventArgs e) =>
		{
			if (power.Active)
			{
				e.Cancel = !TurnOff();
			}
		};
	}

	private void Run()
	{
		//IL_0020: Unknown result type (might be due to invalid IL or missing references)
		//IL_0025: Unknown result type (might be due to invalid IL or missing references)
		//IL_0046: Unknown result type (might be due to invalid IL or missing references)
		//IL_004b: Unknown result type (might be due to invalid IL or missing references)
		//IL_006a: Unknown result type (might be due to invalid IL or missing references)
		//IL_0074: Expected Obj, but got Unknown
		power.Recover();
		Refresh();
		Window val = window;
		Rect workArea = SystemParameters.WorkArea;
		((FrameworkElement)val).Width = Math.Min(800.0, workArea.Width);
		Window val2 = window;
		Rect workArea2 = SystemParameters.WorkArea;
		((FrameworkElement)val2).Height = Math.Min(780.0, workArea2.Height);
		try
		{
			window.ShowDialog();
		}
		finally
		{
			if (power.Active)
			{
				power.Disable();
			}
		}
	}


	private void Refresh()
	{
		//IL_00dd: Unknown result type (might be due to invalid IL or missing references)
		//IL_00c8: Unknown result type (might be due to invalid IL or missing references)
		//IL_00e2: Unknown result type (might be due to invalid IL or missing references)
		//IL_00ec: Expected Obj, but got Unknown
		//IL_0116: Unknown result type (might be due to invalid IL or missing references)
		//IL_0120: Expected Obj, but got Unknown
		//IL_0163: Unknown result type (might be due to invalid IL or missing references)
		//IL_016d: Expected Obj, but got Unknown
		//IL_0173: Unknown result type (might be due to invalid IL or missing references)
		//IL_019d: Unknown result type (might be due to invalid IL or missing references)
		//IL_018d: Unknown result type (might be due to invalid IL or missing references)
		bool active = power.Active;
		Control<TextBlock>("Action").Text = labels[active ? "off" : "on"];
		Control<TextBlock>("Status").Text = labels[active ? "act" : "inact"];
		Control<TextBlock>("Hint").Text = labels[active ? "hintOn" : "hintOff"];
		((Shape)Control<Ellipse>("Dot")).Fill = (Brush)(object)(active ? Brushes.Aquamarine : Brushes.Lavender);
		Control<Border>("Badge").Background = (Brush)new SolidColorBrush(active ? Color.FromArgb((byte)53, (byte)74, (byte)229, (byte)177) : Color.FromArgb((byte)34, (byte)198, (byte)206, byte.MaxValue));
		((Shape)Control<Ellipse>("Orb")).Fill = (Brush)((FrameworkElement)window).Resources[(object)(active ? "Awake" : "Rest")];
		((UIElement)Control<FrameworkElement>("Stars")).Visibility = (Visibility)(active ? 1 : 0);
		Button val = Control<Button>("Toggle");
		((Control)val).Background = (Brush)((FrameworkElement)window).Resources[(object)(active ? "StopBrush" : "StartBrush")];
		DropShadowEffect val2 = ((DropShadowEffect)((UIElement)val).Effect).Clone();
		val2.Color = (active ? Color.FromRgb((byte)222, (byte)64, (byte)88) : Color.FromRgb((byte)0, (byte)153, (byte)132));
		((UIElement)val).Effect = (Effect)(object)val2;
		AutomationProperties.SetName((DependencyObject)(object)val, Control<TextBlock>("Action").Text);
		Control<TextBlock>("Note").Text = labels[elapsed.IsRunning ? "note" : "lidNote"];
		((UIElement)Control<StackPanel>("Running")).Visibility = (Visibility)((!elapsed.IsRunning) ? 2 : 0);
		((UIElement)Control<Grid>("Choices")).Visibility = (Visibility)(elapsed.IsRunning ? 2 : 0);
	}

	private void Error(Exception ex)
	{
		//IL_002e: Unknown result type (might be due to invalid IL or missing references)
		MessageBox.Show(window, labels["err"] + "\n" + ex.Message, "OpenSleep", (MessageBoxButton)0, (MessageBoxImage)16);
	}

	private bool TurnOn()
	{
		if (!power.Active)
		{
			try
			{
				power.Enable();
			}
			catch (Exception ex)
			{
				Error(ex);
				return false;
			}
			timer.Start();
			Refresh();
		}
		return true;
	}

	private bool TurnOff()
	{
		Cancel();
		try
		{
			power.Disable();
		}
		catch (Exception ex)
		{
			Error(ex);
			return false;
		}
		timer.Stop();
		Refresh();
		return true;
	}

	private void Preset(string name, int minutes)
	{
		((ContentControl)Control<Button>(name)).Content = minutes + " " + labels["min"];
		Bind(name, () =>
		{
			Start(minutes);
		});
	}

	private void Custom()
	{
		TextBox val = Control<TextBox>("Minutes");
		if (!int.TryParse(val.Text, out var result) || result < 1 || result > 720)
		{
			Control<TextBlock>("Note").Text = labels["range"];
			((UIElement)val).Focus();
			((TextBoxBase)val).SelectAll();
		}
		else
		{
			Start(result);
		}
	}

	private void Start(int minutes)
	{
		if (TurnOn())
		{
			duration = TimeSpan.FromMinutes((double)minutes);
			elapsed.Restart();
			Refresh();
			Tick();
		}
	}

	private void Cancel()
	{
		elapsed.Reset();
		Refresh();
	}

	private void Tick()
	{
		//IL_00c5: Unknown result type (might be due to invalid IL or missing references)
		try
		{
			if (power.PlanChanged())
			{
				TurnOff();
				return;
			}
		}
		catch (Exception ex)
		{
			timer.Stop();
			TurnOff();
			Error(ex);
			return;
		}
		if (elapsed.IsRunning)
		{
			int num = (int)Math.Ceiling((duration - elapsed.Elapsed).TotalSeconds);
			if (num > 0)
			{
				Control<TextBlock>("Countdown").Text = $"{num / 60:D2}:{num % 60:D2}";
			}
			else if (TurnOff() && !System.Windows.Forms.Application.SetSuspendState((System.Windows.Forms.PowerState)0, false, false))
			{
				MessageBox.Show(window, labels["sleepError"], "OpenSleep");
			}
		}
	}
}
