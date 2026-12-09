namespace PolePosition.API.DTOs;

public enum RecommendationSource
{
    ContentBased,
    PopularityBased
}

public class RecommendationDto
{
    public int SessionTypeId { get; set; }
    public string SessionTypeName { get; set; } = string.Empty;
    public RecommendationSource Source { get; set; }
    public string Reason { get; set; } = string.Empty;
}