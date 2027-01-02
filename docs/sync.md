# Sync

This is the design of the sync between the devices of one person. Sync is
optional. The app works in full without it.

## What it does

- Two devices on the same network talk directly. There is no server and no
  account.
- Both devices must be on, with the app open.
- Each device holds the full data. No device is the main one.
- Changes pass through devices. If A syncs with B, and B later syncs with C,
  then C gets the changes of A.

## Who can attack it

The design expects these attackers:

- A person on the same network who reads, changes, delays, or repeats the
  traffic.
- A person on the same network who connects to the app, or pretends to be one
  of the devices.
- A person who has a device that the user removed.

The design does not protect against these cases:

- A person who controls an unlocked linked device. That device holds the data.
- A removed device keeps the data that it has. It can also send changes to a
  linked device that did not hear about the removal.
- A person on the network can see that a device runs Kabinett, and how much
  traffic it sends.

## Keys

- Each device makes an X25519 key pair at the first use of sync.
- The secret key is in the secure storage of the platform. No backup, export,
  or sync holds it.
- If the key is lost, the user links the device again. The collection stays
  readable, because the database does not use this key.
- The id of a device in the list of devices comes from its public key.

## Connection

- The devices use the Noise protocol, revision 34:
  `Noise_XX_25519_ChaChaPoly_SHA256`. The ciphers come from libsodium. A test
  compares the messages with the public test vectors.
- The prologue is `Kabinett sync 1`.
- Each side proves its key. All data after the handshake is encrypted, and each
  connection has new keys. A key that a person steals later does not open old
  traffic.
- The device that connects learns the key of the other side first. If it does
  not know that key, it stops before it shows its own key.
- The device that answers looks for the key in its list of linked devices. If
  the key is not there, it says "not linked" and closes. It sends no name and
  no data.
- A handshake has 10 seconds. A device answers at most 8 handshakes at a time.
  When one more comes, the oldest one closes.

## Discovery

- The app uses the local discovery of the platform (mDNS) with the service
  `_kabinett._tcp`.
- The name of the service is 8 random characters. It is new at each start of
  the app. The message holds no user name, no device name, and no count.
- If discovery finds nothing, the user types an address.

## Linking

One device opens a link window. The window closes after 2 minutes, after one
link, or after 5 attempts with digits. An attempt with a wrong code does not
count, because nobody can guess a secret of 16 bytes. A device answers a request
to link only while its window is open.

### With a QR code

1. The window shows a QR code with the public key, the addresses, and a random
   secret of 16 bytes.
2. The other device scans the code, connects, and checks that the key is the key
   in the code. A device in the middle has a different key, so this stops it.
3. The other device sends `HMAC-SHA256(secret, "link" + handshake hash)`. This
   shows that it saw the code. The secret does not go across the network.

### With six digits

This is the method of the numeric comparison in Bluetooth pairing.

1. The device that answers selects a random value of 16 bytes and sends its
   HMAC over the handshake hash. This fixes the value before it sees the value
   of the other side.
2. The device that connects sends its own random value.
3. The device that answers sends its value. The other side checks it.
4. Both devices calculate `HMAC-SHA256(both values, "digits" + handshake hash)`
   and show it as six digits.
5. The user compares the digits and confirms on both devices.

The handshake hash includes the keys of both sides. A device in the middle has
two different handshakes, and it cannot select a value after it sees the other
one. Its chance is 1 in 1 000 000 for each attempt, and each attempt needs the
user to confirm.

## Messages

Each Noise message has a length of 2 bytes in front of it. One or more Noise
messages hold one message of the app: one byte for the kind, four bytes for the
length, and the content. JSON content is compressed. A message has at most 16 MB
after it is unpacked. Before the two devices know each other, a message has at
most 16 KB.

| Kind | Content |
| --- | --- |
| hello | Protocol version, data version, device id, device name, database id, wall clock, the number of its own last row, and how many rows it has from which database of the other device |
| refuse | The reason: not linked, removed, app version, or clock |
| pull | The number of the last row that the sender has from this database, and if it needs all rows |
| batch | Records, deletion markers, the new last number, and if the sender needs its own rows again |
| changed | There are new rows |
| want | A hash, small or full, and the first byte |
| photo | A part of a photo, or the answer that there is no such photo |
| ping | Shows that the connection lives |

- Each device numbers each row that it learns. The other device asks for all
  rows after the last number that it has. It saves the new number in the same
  transaction as the rows. An interrupted transfer continues at that number.
- A device does not send a row back to the device that it came from.
- If the database id is new, for example after a restore, the count starts at
  zero again. A row that arrives two times has no effect.
- A database can go back in time, for example after a system restores an old
  copy of it. Then the other device has more rows than this database made. The
  two devices see this in their first messages. They send each other all rows,
  also the rows that came from the other device. Version 1.0.0 cannot do this,
  so both devices need a later version.
- An update does not find the rows that were lost before it. A new link does,
  because each device then asks for all rows again. No device must be removed
  for this.
- Records go first. Then small photos go, and then full photos. A device asks
  only for a photo that it does not have. A full photo continues at the byte
  where it stopped, and its hash must be correct.
- After each local write, a device sends "changed" to each connected device.

## When the devices do not agree

- **App version:** if the protocol or the data version is different, both devices
  stop. The older one asks for an update.
- **Clock:** if the clocks differ by more than 10 minutes, both devices stop and
  ask the user to set the date and time to automatic. A device also refuses a
  stamp that is more than 10 minutes in its future. That stamp can come from a
  third device. So the clocks of all linked devices must be less than 10 minutes
  apart, and not only the clocks of the two devices that connect.
- When the two clocks agree again, a device corrects the stamps that it made
  while its clock was wrong. The order of its changes stays the same.

## Removal

- The user removes a device on any linked device. That device writes this into a
  record that syncs, so the other devices refuse it after their next sync.
- The mark of a removal never goes away, and no deletion marker removes it.
- A removed device hears "removed" at its next connection, and the app says so.
  It forgets the link to the device that said this. When it has no link left, it
  makes a new key. The user can link it again after that.
- If a device hears "removed" while it scans a code, it forgets all its links and
  makes a new key at once. Then the user can scan the code again.
- A device that connects to a device that it removed does not get the links of
  the other side. It says that the user removed that device.
- If two devices removed each other, each one forgets its links when the other
  one says "removed", and makes a new key when it has no link left. The first
  attempts to link can fail for this reason. Then the user tries again.
- After "removed", the connection ends in 2 seconds or less, also when the other
  device reads nothing.
- The app says that the removed device keeps the data that it has.

## Merge rules

Sync, file merge, and restore use the same merge code.

- The app compares field by field. The later change wins.
- A hybrid logical clock orders the changes. The device id breaks a tie.
- The history keeps the value that loses.
- An item in the trash comes back if the other side edited it later. The app
  tells the user.
- "Delete for all time" wins over each earlier edit. Its marker syncs.
- Tags, photos, and set entries are single records, not lists.
- Two devices that mark the same set entry make the same thing and the same
  copy, because the ids come from the id of the entry.
- Each field keeps its clock, and each deletion keeps its marker. The merge does
  not need the history, so a device can be away for a year.
