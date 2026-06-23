#!/bin/bash
# notify_telegram.sh - Send a message via Telegram bot

# Environment variables: TOKEN and CHAT_ID must be set
if [ -z "$TOKEN" ] || [ -z "$CHAT_ID" ]; then
    echo "Error: TOKEN and CHAT_ID environment variables must be set" >&2
    exit 1
fi

MESSAGE="$1"
if [ -z "$MESSAGE" ]; then
    echo "Error: No message provided" >&2
    exit 1
fi

# Send message via Telegram Bot API
RESPONSE=$(curl -s -X POST "https://api.telegram.org/bot$TOKEN/sendMessage" \
    -d chat_id="$CHAT_ID" \
    -d text="$MESSAGE" \
    -d parse_mode="HTML")

# Check if the request was successful (optional)
if ! echo "$RESPONSE" | grep -q '"ok":true'; then
    echo "Failed to send Telegram message: $RESPONSE" >&2
    exit 1
fi

exit 0