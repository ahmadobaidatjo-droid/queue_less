const {onDocumentUpdated} = require("firebase-functions/v2/firestore");
const {logger} = require("firebase-functions");
const admin = require("firebase-admin");

admin.initializeApp();

const messages = {
  serving: (ticket) => ({
    title: "Your turn is ready",
    body: `Ticket #${ticket.ticketNumber} is being served at ${ticket.queueName}.`,
  }),
  noShow: (ticket) => ({
    title: "Ticket marked as no-show",
    body: `Ticket #${ticket.ticketNumber} was marked as a no-show.`,
  }),
  cancelled: (ticket) => ({
    title: "Ticket cancelled",
    body: `Ticket #${ticket.ticketNumber} in ${ticket.queueName} was cancelled.`,
  }),
};

exports.notifyTicketStatusChange = onDocumentUpdated(
    "tickets/{ticketId}",
    async (event) => {
      const before = event.data.before.data();
      const ticket = event.data.after.data();
      if (!ticket || before.status === ticket.status) return;

      const createMessage = messages[ticket.status];
      if (!createMessage || !ticket.userId) return;

      const user = await admin.firestore()
          .collection("users")
          .doc(ticket.userId)
          .get();
      const tokens = user.get("fcmTokens");
      if (!Array.isArray(tokens) || tokens.length === 0) return;
      const validTokens = tokens.filter(
          (token) => typeof token === "string" && token);
      if (validTokens.length === 0) return;

      const notification = createMessage(ticket);
      const response = await admin.messaging().sendEachForMulticast({
        tokens: validTokens,
        notification,
        data: {
          ticketId: event.params.ticketId,
          status: ticket.status,
        },
        android: {
          priority: "high",
          notification: {
            channelId: "queue_updates",
          },
        },
        apns: {
          payload: {
            aps: {
              sound: "default",
            },
          },
        },
      });

      const invalidTokens = [];
      response.responses.forEach((result, index) => {
        if (!result.success &&
            result.error &&
            ["messaging/registration-token-not-registered",
              "messaging/invalid-registration-token"].includes(
                result.error.code)) {
          invalidTokens.push(validTokens[index]);
        }
      });
      if (invalidTokens.length > 0) {
        await user.ref.update({
          fcmTokens: admin.firestore.FieldValue.arrayRemove(...invalidTokens),
        });
      }
      logger.info("Ticket notification sent", {
        ticketId: event.params.ticketId,
        status: ticket.status,
        successCount: response.successCount,
      });
    },
);
