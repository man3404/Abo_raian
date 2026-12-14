const express = require('express');
const admin = require('firebase-admin');
const cron = require('node-cron');

const serviceAccount =
    require('./serviceAccountKey.json');

admin.initializeApp({
  credential:
      admin.credential.cert(
          serviceAccount),
});

const db = admin.firestore();
const messaging = admin.messaging();

const app = express();

app.use(express.json());

/* =====================================================
   ✅ تحويل هجري → ميلادي
===================================================== */

function hijriToGregorian(
  hYear,
  hMonth,
  hDay,
) {

  const hijriEpoch =
      new Date(622, 6, 16);

  const totalHijriDays =

      ((hYear - 1) * 354.36707) +

      ((hMonth - 1) * 29.53059) +

      hDay;

  return new Date(

    hijriEpoch.getTime() +

        (totalHijriDays * 86400000),
  );
}

/* =====================================================
   ✅ تحليل التاريخ
===================================================== */

function parseAnyDate(dateString) {

  if (!dateString) return null;

  // dd/mm/yyyy
  if (dateString.includes('/')) {

    const parts =
        dateString.split('/');

    const day =
        parseInt(parts[0]);

    const month =
        parseInt(parts[1]);

    const year =
        parseInt(parts[2]);

    // ميلادي
    if (year > 1500) {

      return new Date(
        year,
        month - 1,
        day,
      );
    }

    // هجري
    return hijriToGregorian(
      year,
      month,
      day,
    );
  }

  // ISO
  const isoDate =
      new Date(dateString);

  if (
      !isNaN(
        isoDate.getTime(),
      )
  ) {

    return isoDate;
  }

  return null;
}

/* =====================================================
   ✅ الفحص والإرسال
===================================================== */

async function checkAndNotify() {

  const now = new Date();

  const today = new Date(
    now.getFullYear(),
    now.getMonth(),
    now.getDate(),
  );

  console.log(
      '\n========================================',
  );

  console.log(
      '🔍 Check started:',
      now.toLocaleString('ar-SA'),
  );

  console.log(
      '========================================',
  );

  try {

    const snapshot =
        await db
            .collection('contracts')
            .where(
              'status',
              '==',
              'active',
            )
            .get();

    console.log(
      `📋 Active contracts: ${snapshot.docs.length}`,
    );

    let sent = 0;

    const userNotifications = {};

    /* ============================================
       ✅ فحص العقود
    ============================================ */

    for (const doc of snapshot.docs) {

      const contract =
          doc.data();

      console.log(
        `\n🏠 ${contract.tenantName || 'Unknown'}`,
      );

      let dueDate = null;

      let installmentAmount =
          null;

      let hasInstallments = false;
      let hasUnpaidInstallment = false;

      /* ============================================
         ✅ installments
      ============================================ */

      if (

          contract.installments &&

          Array.isArray(
              contract.installments,
          )

      ) {

        hasInstallments = true;

        if (contract.installments.length === 0) {
          console.log('✅ No installments - skip notification');
          continue;
        }

        console.log(
          `   💳 Installments: ${contract.installments.length}`,
        );

        for (

            let i = 0;

            i <
                contract.installments
                    .length;

            i++

        ) {

          const inst =
              contract.installments[i];

          if (!inst.isPaid) {
            hasUnpaidInstallment = true;
          }

          const instDate =
              parseAnyDate(
                  inst.dueDate,
              );

          if (!instDate) {

            console.log(
              `      [${i}] Invalid date`,
            );

            continue;
          }

          const daysRemaining =
              Math.ceil(

                (instDate - today) /
                    86400000,

              );

          console.log(

            `      [${i}] dueDate: ${inst.dueDate} → ${daysRemaining} days, isPaid: ${inst.isPaid}`,

          );

          // أول قسط غير مدفوع
          if (

              !inst.isPaid &&

              daysRemaining <= 10

          ) {

            dueDate =
                instDate;

            installmentAmount =
                inst.amount;

            console.log(
              '      ✅ Found upcoming installment!',
            );

            break;
          }
        }

        if (!hasUnpaidInstallment) {
          console.log('✅ All installments are paid - skip notification');
          continue;
        }
      }

      /* ============================================
         ✅ fallback
      ============================================ */

      if (

          !hasInstallments &&

          !dueDate &&

          contract.contractDate

      ) {

        const contractDate =
            parseAnyDate(
                contract.contractDate,
            );

        if (contractDate) {

          dueDate =
              new Date(contractDate);

          const rentType =

              (
                contract.rentType || ''
              ).toLowerCase();

          if (

              rentType.includes(
                  'ربع',
              ) ||

              rentType.includes(
                  'quarter',
              )

          ) {

            dueDate.setMonth(
              dueDate.getMonth() + 3,
            );

          } else if (

              rentType.includes(
                  'سنوي',
              ) ||

              rentType.includes(
                  'year',
              )

          ) {

            dueDate.setFullYear(
              dueDate.getFullYear() + 1,
            );

          } else {

            // شهري
            dueDate.setMonth(
              dueDate.getMonth() + 1,
            );
          }
        }
      }

      /* ============================================
         ✅ لا يوجد تاريخ
      ============================================ */

      if (!dueDate) {

        console.log(
            '   ⚠️ No due date found',
        );

        continue;
      }

      const daysRemaining =
          Math.ceil(

            (dueDate - today) /
                86400000,

          );

      console.log(
        `   📅 Final due: ${dueDate.toLocaleDateString('ar-SA')}`,
      );

      console.log(
        `   ⏰ Days remaining: ${daysRemaining}`,
      );

      /* ============================================
         ✅ خلال 10 أيام أو متأخر
      ============================================ */

      if (daysRemaining <= 10) {

        const userId =
            contract.userId;

        if (!userId) continue;

        const amount =

            installmentAmount ||

            contract.rentAmount ||

            '0';

        if (!userNotifications[userId]) {

          userNotifications[userId] =
              [];
        }

        userNotifications[userId]
            .push({

          propertyName:
              contract.propertyName ||
              'غير محدد',

          tenantName:
              contract.tenantName ||
              'مستأجر',

          phone:
              contract.phone ||
              'غير متوفر',

          contractNumber:
              contract.contractNumber ||
              'غير متوفر',

          apartmentNumber:
              contract.apartmentNumber ||
              'غير محدد',

          ownerName:
              contract.ownerName ||
              'غير محدد',

          amount,

          paymentAmount:
              installmentAmount ||
              contract.rentAmount ||
              '0',

          dueDate:
              dueDate.toLocaleDateString(
                  'ar-SA',
              ),

          paymentDate:
              dueDate.toLocaleDateString(
                  'ar-SA',
              ),

          daysRemaining,

        });

      } else {

        console.log(
          `   ℹ️ Not due yet (${daysRemaining} days)`,
        );
      }
    }

    /* ============================================
       ✅ إرسال الإشعارات
    ============================================ */

    for (const userId of Object.keys(userNotifications)) {

      const items = userNotifications[userId];

      /* ============================================
         ✅ جلب الأجهزة الموثوقة
      ============================================ */

      const trustedDevicesSnapshot =
          await db
              .collection('users')
              .doc(userId)
              .collection('tokens')
              .get();

      const trustedDevices =
          trustedDevicesSnapshot.docs.map(d => d.data().deviceId);

      console.log(
        `✅ Trusted devices: ${trustedDevices.length}`,
      );

      /* ============================================
         ✅ جلب التوكنات
      ============================================ */

      const tokenSnapshot =
          await db
              .collection('users')
              .doc(userId)
              .collection('tokens')
              .get();

      if (tokenSnapshot.empty) {

        console.log(
            '⚠️ No FCM token',
        );

        continue;
      }

      /* ============================================
         ✅ إرسال إشعار مستقل لكل دفعة
      ============================================ */

      for (const item of items) {

        const isLate =
            item.daysRemaining < 0;

        const title = isLate
            ? '⚠️ دفعة متأخرة'
            : '⏰ دفعة مستحقة قريباً';

        const body =

            `🏢 ${item.propertyName}\n` +

            `👤 ${item.tenantName}\n` +

            `📱 ${item.phone}\n` +

            `📄 رقم العقد: ${item.contractNumber}\n` +

            `🚪 رقم الشقة: ${item.apartmentNumber}\n` +

            `👨‍💼 المالك: ${item.ownerName}\n\n` +

            (
              isLate
                ? `⚠️ متأخر ${Math.abs(item.daysRemaining)} أيام\n\n`
                : `⏰ متبقي ${item.daysRemaining} أيام\n\n`
            ) +

            `📅 تاريخ القسط: ${item.dueDate}\n` +

            `💰 مبلغ القسط: ${item.amount} ريال`;

        /* ============================================
           ✅ لكل جهاز
        ============================================ */

        for (
            const tokenDoc of tokenSnapshot.docs
        ) {

          const tokenData =
              tokenDoc.data();

          const token =
              tokenData?.token;

          // ✅ التعديل النهائي الصحيح
          const deviceId =
              tokenData?.deviceId;

          if (!token) continue;

          /* ============================================
             ✅ تجاهل الأجهزة غير الموثوقة
          ============================================ */

          if (
              !trustedDevices.includes(
                  deviceId,
              )
          ) {

            console.log(
              `⛔ Device not trusted: ${deviceId}`,
            );

            continue;
          }

          try {

            await messaging.send({

              token,

              notification: {
                title,
                body,
              },

              data: {
                type: 'rent_due',

                notificationId:
                    `${Date.now()}_${Math.random()}`,
              },

              android: {

                priority: 'high',

                notification: {

                  channelId:
                      'rent_channel',

                  sound: 'default',

                  tag:
                      `${Date.now()}_${Math.random()}`,
                },
              },

              apns: {
                payload: {
                  aps: {
                    sound: 'default',
                  },
                },
              },

            });

            sent++;

            console.log(
              `✅ SENT TO TRUSTED DEVICE`,
            );

          } catch (error) {

            console.log(
              `❌ FAILED: ${error.message}`,
            );

            // حذف التوكن التالف
            if (

                error.code ===
                    'messaging/registration-token-not-registered'

                ||

                error.code ===
                    'messaging/invalid-registration-token'

            ) {

              await tokenDoc.ref.delete();

              console.log(
                  '🗑️ Invalid token deleted',
              );
            }
          }
        }
      }
    }

    console.log(
        '\n========================================',
    );

    console.log(
      `🎉 Total sent: ${sent} notifications`,
    );

    console.log(
        '========================================\n',
    );

  } catch (error) {

    console.log(
      '❌ SERVER ERROR:',
      error,
    );
  }
}

/* =====================================================
   ✅ تشغيل السيرفر
===================================================== */

console.log(
    '🚀 Starting Rent Server...',
);

console.log(
    '⏰ Schedule: Every 15 minutes',
);

// تشغيل مباشر
checkAndNotify();

// كل 15 دقيقة
cron.schedule(
  '*/15 * * * *',

  async () => {

    await checkAndNotify();

  },
);

// API يدوي
app.post(
  '/check-now',

  async (req, res) => {

    const result =
        await checkAndNotify();

    res.json(result);

  },
);

// الصفحة الرئيسية
app.get('/', (req, res) => {

  res.json({
    status: 'running',
    schedule: 'Every 15 minutes',
  });

});

// تشغيل السيرفر
const PORT =
    process.env.PORT || 3000;

app.listen(PORT, () => {

  console.log(
    `🌐 http://localhost:${PORT}`,
  );

});