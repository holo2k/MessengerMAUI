using System.Collections.Concurrent;

namespace Messenger.Maui.Services;

public interface IAvatarImageClient
{
    Task<byte[]?> GetAsync(string? objectId, CancellationToken cancellationToken = default);
}

public sealed class AvatarImageClient(IMessageAttachmentClient attachments) : IAvatarImageClient
{
    private readonly ConcurrentDictionary<Guid, byte[]> _cache = new();

    public async Task<byte[]?> GetAsync(string? objectId, CancellationToken cancellationToken = default)
    {
        if (!Guid.TryParse(objectId, out var id))
        {
            return null;
        }
        if (_cache.TryGetValue(id, out var cached))
        {
            return cached;
        }

        using var buffer = new MemoryStream();
        await attachments.DownloadAsync(id, buffer, cancellationToken);
        var bytes = buffer.ToArray();
        _cache.TryAdd(id, bytes);
        return bytes;
    }
}
