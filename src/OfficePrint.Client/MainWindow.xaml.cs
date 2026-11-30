using System.IO;
using System.Reflection;
using System.Windows;
using System.Windows.Controls;
using Microsoft.Win32;
using OfficePrint.Core;

namespace OfficePrint.Client;

public partial class MainWindow : Window
{
    private bool busy;

    public MainWindow()
    {
        InitializeComponent();
        VersionLabel.Text = $"Сборка {Assembly.GetExecutingAssembly().GetName().Version}";
    }

    private async void Window_Loaded(object sender, RoutedEventArgs e) => await Reload();
    private async void Refresh_Click(object sender, RoutedEventArgs e) => await Reload();

    private static string CatalogPath()
    {
        const string key = @"Software\OfficePrint";
        using var user = Registry.CurrentUser.OpenSubKey(key);
        using var machine = Registry.LocalMachine.OpenSubKey(key);
        return Environment.ExpandEnvironmentVariables(
            user?.GetValue("CatalogPath") as string ?? machine?.GetValue("CatalogPath") as string
            ?? Path.Combine(AppContext.BaseDirectory, "catalog.json"));
    }

    private async Task Reload()
    {
        SetBusy(true);
        Printers.ItemsSource = null;
        try
        {
            var path = CatalogPath();
            var result = await Task.Run(() =>
            {
                var catalog = PrinterCatalog.Parse(File.ReadAllText(path));
                return (Catalog: catalog, Default: WindowsPrinter.GetDefault());
            });
            Printers.ItemsSource = result.Catalog.Printers;
            CurrentPrinter.Text = $"По умолчанию: {result.Default}";
            Status.Text = result.Catalog.Printers.Count == 0
                ? "Каталог пуст. Администратору нужно настроить CatalogPath и подготовить общие очереди."
                : "Выберите принтер. Если нужны драйверы, их заранее разворачивает администратор.";
        }
        catch (Exception ex)
        {
            Status.Text = $"Не удалось загрузить каталог или прочитать настройки печати: {ex.Message}";
        }
        finally { SetBusy(false); }
    }

    private async void Apply_Click(object sender, RoutedEventArgs e)
    {
        if (Printers.SelectedItem is not PrinterEntry printer) return;
        SetBusy(true);
        Status.Text = "Подключение очереди… Дождитесь завершения операции Windows.";
        try
        {
            var current = await Task.Run(() =>
            {
                WindowsPrinter.ConnectAndSetDefault(printer.Queue);
                return WindowsPrinter.GetDefault();
            });
            CurrentPrinter.Text = $"По умолчанию: {current}";
            Status.Text = $"Выбрано: {printer.Name}. Документы забирайте: {printer.Location}. " +
                "В уже открытых приложениях может потребоваться выбрать принтер заново.";
        }
        catch (Exception ex)
        {
            Status.Text = $"Не удалось применить выбор: {ex.Message} " +
                "Проверьте доступ к очереди и наличие подготовленного драйвера у администратора. " +
                "Если Windows запросила повышение прав, отмените запрос и обратитесь в ИТ.";
        }
        finally { SetBusy(false); }
    }

    private void Printers_SelectionChanged(object sender, SelectionChangedEventArgs e)
    {
        if (ApplyButton is not null) ApplyButton.IsEnabled = !busy && Printers.SelectedItem is PrinterEntry;
    }

    private void SetBusy(bool value)
    {
        busy = value;
        RefreshButton.IsEnabled = !value;
        Printers.IsEnabled = !value;
        ApplyButton.IsEnabled = !value && Printers.SelectedItem is PrinterEntry;
    }
}
