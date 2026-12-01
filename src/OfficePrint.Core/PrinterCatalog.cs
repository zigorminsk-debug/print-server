using System.Text.Json;
using System.Text.Json.Serialization;
using System.Text.RegularExpressions;

namespace OfficePrint.Core;

public sealed record PrinterEntry(string Id, string Name, string Location, string Queue);

public sealed record PrinterCatalog(int SchemaVersion, IReadOnlyList<PrinterEntry> Printers)
{
    private static readonly Regex QueuePattern = new(
        @"^\\\\[^\\/:*?""<>|\s]+\\[^\\/:*?""<>|\r\n]+$",
        RegexOptions.CultureInvariant, TimeSpan.FromSeconds(1));

    public static PrinterCatalog Parse(string json)
    {
        var catalog = JsonSerializer.Deserialize<PrinterCatalog>(json, new JsonSerializerOptions
        {
            PropertyNameCaseInsensitive = true,
            UnmappedMemberHandling = JsonUnmappedMemberHandling.Disallow
        }) ?? throw new InvalidDataException("Каталог пуст.");

        if (catalog.SchemaVersion != 1)
            throw new InvalidDataException("Неподдерживаемая версия каталога.");
        if (catalog.Printers is null)
            throw new InvalidDataException("Не задан список принтеров.");

        var ids = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        foreach (var printer in catalog.Printers)
        {
            if (printer is null || string.IsNullOrWhiteSpace(printer.Id) ||
                string.IsNullOrWhiteSpace(printer.Name) || printer.Location is null)
                throw new InvalidDataException("У принтера должны быть id, name и location.");
            if (!ids.Add(printer.Id))
                throw new InvalidDataException($"Повторяющийся id: {printer.Id}");
            if (string.IsNullOrWhiteSpace(printer.Queue) ||
                printer.Queue != printer.Queue.Trim() || !QueuePattern.IsMatch(printer.Queue) ||
                printer.Queue.Split('\\')[^1] is "." or "..")
                throw new InvalidDataException($"Недопустимая общая очередь у {printer.Id}. Ожидается \\\\server\\queue.");
        }
        return catalog;
    }
}
