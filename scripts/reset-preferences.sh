#!/bin/sh

# Reset window size.
defaults delete com.palantir.gpg-tap-notifier

# Any values configured in the GUI can be reset by deleting the App Group preferences
# and the notification sounds copied into the App Group.
rm -rf ~/Library/Group\ Containers/PXSBYN8444.com.palantir.gpg-tap-notifier/Library/Preferences
rm -rf ~/Library/Group\ Containers/PXSBYN8444.com.palantir.gpg-tap-notifier/Library/Sounds
