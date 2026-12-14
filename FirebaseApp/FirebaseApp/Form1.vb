Imports System.Net.Http
Imports System.Text
Imports Newtonsoft.Json

Public Class Form1

    Private Async Sub Button1_Click(sender As Object, e As EventArgs) Handles Button1.Click

        Dim url As String =
            "https://applicion-39df6-default-rtdb.firebaseio.com/users.json"

        Dim data = New With {
            .name = TextBox1.Text
        }

        Dim json =
            JsonConvert.SerializeObject(data)

        Using client As New HttpClient()

            Dim content As New StringContent(
                json,
                Encoding.UTF8,
                "application/json"
            )

            Dim response =
                Await client.PostAsync(url, content)

            If response.IsSuccessStatusCode Then

                MessageBox.Show("تم الإرسال إلى Firebase 🔥")

            Else

                MessageBox.Show("فشل الربط")

            End If

        End Using

    End Sub

End Class