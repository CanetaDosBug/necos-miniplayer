#pragma once

#include <QString>

// Where the running player listens for other launches ("--use neon-hud", opening a .neco…) and
// the lock that makes sure only one of them gets to be the player. Both are per user, in a folder
// only this user can open: the private runtime folder on Linux (or, when its path is too long for
// a socket, a folder of our own in the temporary folder); the user's own name on Windows.
namespace SingleInstance {
// The local socket's name (a full path outside Windows). Empty: no folder that is safely ours,
// no socket (a second launch then starts another player).
QString socketName();
// The lock file's path, next to the socket whenever there is one.
QString lockPath();
}
