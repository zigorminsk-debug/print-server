using System.Text.Json;
using OfficePrint.Core;
using Xunit;

namespace OfficePrint.Core.Tests;

public class PrinterCatalogTests
{
    private static string Catalog(string queue) => JsonSerializer.Serialize(new
    {
        schemaVersion = 1,
        printers = new[] { new { id = "accounts", name = "Бухгалтерия", location = "205", queue } }
    });

    [Fact]
    public void AcceptsSharedQueue() =>
        Assert.Equal(@"\\print01\Бухгалтерия A4", PrinterCatalog.Parse(Catalog(@"\\print01\Бухгалтерия A4")).Printers[0].Queue);

    [Fact]
    public void AcceptsEmptyCatalog() =>
        Assert.Empty(PrinterCatalog.Parse("""{"schemaVersion":1,"printers":[]}""").Printers);

    [Theory]
    [InlineData("192.168.1.20")]
    [InlineData("https://printer/print")]
    [InlineData(@"\\server\queue\extra")]
    [InlineData(@"\\server\..")]
    [InlineData(@"\\server\queue ")]
    [InlineData("")]
    public void RejectsNonQueuePaths(string queue) =>
        Assert.Throws<InvalidDataException>(() => PrinterCatalog.Parse(Catalog(queue)));

    [Fact]
    public void RejectsDuplicateIds() => Assert.Throws<InvalidDataException>(() => PrinterCatalog.Parse("""
        {"schemaVersion":1,"printers":[
          {"id":"a","name":"First","location":"1","queue":"\\\\server\\one"},
          {"id":"A","name":"Second","location":"2","queue":"\\\\server\\two"}
        ]}
        """));

    [Theory]
    [InlineData("""{"schemaVersion":2,"printers":[]}""")]
    [InlineData("""{"schemaVersion":1,"printers":null}""")]
    [InlineData("""{"schemaVersion":1,"printers":[null]}""")]
    [InlineData("""{"schemaVersion":1,"printers":[{"id":"","name":"x","location":"1","queue":"x"}]}""")]
    public void RejectsInvalidCatalog(string json) =>
        Assert.Throws<InvalidDataException>(() => PrinterCatalog.Parse(json));

    [Fact]
    public void RejectsUnknownFields() => Assert.Throws<JsonException>(() =>
        PrinterCatalog.Parse("""{"schemaVersion":1,"printers":[],"typo":true}"""));
}
