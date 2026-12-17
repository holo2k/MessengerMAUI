using Messenger.Application.Chats;
using Messenger.Application.Identity;
using Messenger.Domain.Chats;

namespace Messenger.Api.Hubs;

public sealed class DemoBot(
    AuthOptions options,
    IServiceScopeFactory scopes,
    IChatEventPublisher publisher,
    ILogger<DemoBot> logger)
{
    public async Task ReplyAsync(Message message, CancellationToken ct)
    {
        if (options.DemoBotUserId is not { } botId || botId == message.SenderUserId ||
            message.Kind != MessageKind.Text)
        {
            return;
        }

        try
        {
            await using var scope = scopes.CreateAsyncScope();
            var chats = scope.ServiceProvider.GetRequiredService<IChatStore>();
            var chat = await chats.FindChatAsync(message.ChatId, ct);
            if (chat is not { Type: ChatType.Direct, DeletedAt: null } ||
                await chats.FindMemberAsync(chat.Id, botId, ct) is not { IsActive: true })
            {
                return;
            }

            var messages = scope.ServiceProvider.GetRequiredService<IMessageService>();
            var reply = await messages.SendAsync(botId, chat.Id, message.Id, MessageKind.Text,
                "Привет! Я демобот. Твоё сообщение получено.", ct);
            await publisher.MessageCreatedAsync(new(chat.Id, reply.Message.Id, reply.Message.Sequence), ct);
        }
        catch (OperationCanceledException) when (ct.IsCancellationRequested)
        {
        }
        catch (Exception exception)
        {
            logger.LogWarning(exception, "Demo bot reply failed for message {MessageId}", message.Id);
        }
    }
}
